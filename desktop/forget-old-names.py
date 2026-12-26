#!/usr/bin/env python3
"""Moves an account's settings from the names WaveOS used before this release to the ones
it uses now: the global shortcuts of Overview and Search, the shell's Search and menu-bar
settings, the Control Center's Overview control, the screen corners that open Overview,
the Dock's apps, Files' and the Store's own settings, the wallpaper, and the files the
browser's style was kept in. Run as the desktop user by apply.sh, after WaveOS is updated.

Anything that is not there is left alone, a file is written only when something in it
changed, and running it again changes nothing. The window manager and KGlobalAccel read
the shortcut file at the next login, so this does not ask them to reload. `--hot-corners`
moves only the Overview corners' kwinrc group; apply-layout.sh runs that before it
reconfigures the window manager, so the corners work in the first session.
"""

import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

HOME = Path(os.environ.get("HOME") or Path.home())
CONFIG = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config")
DATA = Path(os.environ.get("XDG_DATA_HOME") or HOME / ".local" / "share")
CACHE = Path(os.environ.get("XDG_CACHE_HOME") or HOME / ".cache")

# ---------------------------------------------------------------------------------------
# Reading and writing files.


def read(path):
    try:
        return path.read_text(encoding="utf-8")
    except (FileNotFoundError, NotADirectoryError, IsADirectoryError):
        return None


def write(path, text):
    path.parent.mkdir(parents=True, exist_ok=True)
    beside = path.with_name(path.name + ".waveos-new")
    mode = path.stat().st_mode & 0o7777 if path.exists() else 0o644
    beside.write_text(text, encoding="utf-8")
    os.chmod(beside, mode)
    os.replace(beside, path)


def replace_in_file(path, replacements):
    text = read(path)
    if text is None:
        return
    new = text
    for old, now in replacements:
        new = new.replace(old, now)
    if new != text:
        write(path, new)


# ---------------------------------------------------------------------------------------
# Global shortcuts. The effect and the key script were renamed, and an action left under
# an old name holds its keys against the new one: the old action's key goes to the new
# action when that has none, the old action is removed, and a new action with no key at
# all is given its default.

SHORTCUTS = CONFIG / "kglobalshortcutsrc"
ABSENT = "@waveos-absent@"
# (old action, new action, default key, description). Descriptions have no commas, as
# kwriteconfig6 writes the three fields separated by them.
SHORTCUTS_MOVED = [
    ("WaveOS Mission Control", "WaveOS Overview", "Ctrl+Up", "Overview"),
    ("WaveOS Mission Control (F3)", "WaveOS Overview (F3)", "F3", "Overview from F3"),
    ("WaveOS Mission Control (key)", "WaveOS Overview (key)", "Launch (C)", "Overview from the keyboard's own key"),
    ("WaveOS App Expos\u00e9", "WaveOS App Windows", "Ctrl+Down", "App Windows: the front app's windows"),
    ("WaveOS Spotlight", "WaveOS Search", "Meta+Space", "Search"),
    ("WaveOS Spotlight (Alt)", "WaveOS Search (Alt)", "Alt+Space", "Search from the key beside the space bar"),
]


def kread(key):
    answer = subprocess.run(
        ["kreadconfig6", "--file", str(SHORTCUTS), "--group", "kwin", "--key", key, "--default", ABSENT],
        capture_output=True, text=True, check=False)
    if answer.returncode != 0:
        return ABSENT
    return answer.stdout.rstrip("\n")


def kwrite(key, value):
    subprocess.run(["kwriteconfig6", "--file", str(SHORTCUTS), "--group", "kwin", "--key", key, value],
                   capture_output=True, check=False)


def kdelete(key):
    subprocess.run(["kwriteconfig6", "--file", str(SHORTCUTS), "--group", "kwin", "--key", key, "--delete"],
                   capture_output=True, check=False)


def migrate_shortcuts(read_value=kread, write_value=kwrite, delete_value=kdelete, available=None):
    if available is None:
        available = (SHORTCUTS.exists() and shutil.which("kreadconfig6")
                     and shutil.which("kwriteconfig6"))
    if not available:
        return
    for old, new, default, description in SHORTCUTS_MOVED:
        old_value = read_value(old)
        new_value = read_value(new)
        if old_value != ABSENT:
            old_key = old_value.split(",", 1)[0]
            if old_key in ("", "none"):
                old_key = "none"
            if new_value == ABSENT:
                write_value(new, "%s,none,%s" % (old_key, description))
            elif new_value.split(",", 1)[0] in ("", "none"):
                write_value(new, "%s,none,%s" % (old_key, description))
            delete_value(old)
        elif new_value == ABSENT:
            write_value(new, "%s,none,%s" % (default, description))


# ---------------------------------------------------------------------------------------
# Groups of the shell's own settings file, and the launchers the Dock keeps.

def is_section(line):
    text = line.strip()
    return len(text) > 2 and text[0] == "[" and text[-1] == "]"


def rename_group(path, old, new):
    text = read(path)
    if text is None:
        return
    lines = text.splitlines(keepends=True)
    old_head = next((i for i, line in enumerate(lines) if line.strip() == "[%s]" % old), None)
    if old_head is None:
        return
    new_head = next((i for i, line in enumerate(lines) if line.strip() == "[%s]" % new), None)
    if new_head is None:
        lines[old_head] = lines[old_head].replace("[%s]" % old, "[%s]" % new, 1)
        write(path, "".join(lines))
        return

    def end_of(head):
        return next((j for j in range(head + 1, len(lines)) if is_section(lines[j])), len(lines))

    old_end = end_of(old_head)
    new_end = end_of(new_head)
    have = {line.split("=", 1)[0].strip() for line in lines[new_head + 1:new_end]
            if "=" in line and not line.lstrip().startswith(("#", ";"))}
    add = []
    for line in lines[old_head + 1:old_end]:
        if "=" in line and not line.lstrip().startswith(("#", ";")):
            key = line.split("=", 1)[0].strip()
            if key not in have:
                have.add(key)
                add.append(line if line.endswith("\n") else line + "\n")
    del lines[old_head:old_end]
    new_head = next(i for i, line in enumerate(lines) if line.strip() == "[%s]" % new)
    new_end = end_of(new_head)
    if add:
        if new_end > 0 and not lines[new_end - 1].endswith("\n"):
            lines[new_end - 1] += "\n"
        lines[new_end:new_end] = add
    write(path, "".join(lines))


def rename_key(path, group, old_key, new_key):
    """Renames one key in one group. When both names are there, the new one keeps its value."""
    text = read(path)
    if text is None:
        return
    lines = text.splitlines(keepends=True)
    head = next((i for i, line in enumerate(lines) if line.strip() == "[%s]" % group), None)
    if head is None:
        return
    end = next((j for j in range(head + 1, len(lines)) if is_section(lines[j])), len(lines))
    old_line = None
    new_line = None
    for i in range(head + 1, end):
        line = lines[i]
        if "=" not in line or line.lstrip().startswith(("#", ";")):
            continue
        key = line.split("=", 1)[0].strip()
        if key == old_key:
            old_line = i
        elif key == new_key:
            new_line = i
    if old_line is None:
        return
    if new_line is None:
        _, equals, after = lines[old_line].partition("=")
        lines[old_line] = new_key + equals + after
    else:
        del lines[old_line]
    write(path, "".join(lines))


def migrate_shell_settings():
    path = CONFIG / "waveosshellrc"
    rename_group(path, "Spotlight", "Search")
    # The magnifying glass in the menu bar was "Spotlight" in the release before.
    rename_key(path, "MenuBar", "Spotlight", "Search")


def migrate_hot_corners():
    # Settings wrote the corners that open Overview under the effect's old id.
    rename_group(CONFIG / "kwinrc", "Effect-waveos_missioncontrol", "Effect-waveos_overview")


def migrate_control_center():
    path = CONFIG / "waveos" / "controlcenter.json"
    text = read(path)
    if text is None:
        return
    try:
        layout = json.loads(text)
    except ValueError:
        return
    if not isinstance(layout, dict):
        return
    controls_changed = False
    controls = layout.get("controls")
    if isinstance(controls, list):
        mapped = []
        seen = set()
        for value in controls:
            if value == "mission":
                value = "overview"
                controls_changed = True
            if value == "overview" and value in seen:
                controls_changed = True
                continue
            if isinstance(value, str):
                seen.add(value)
            mapped.append(value)
        if controls_changed:
            layout["controls"] = mapped
    sizes_changed = False
    sizes = layout.get("sizes")
    if isinstance(sizes, dict) and "mission" in sizes:
        if "overview" not in sizes:
            sizes["overview"] = sizes["mission"]
        del sizes["mission"]
        sizes_changed = True
    if controls_changed or sizes_changed:
        write(path, json.dumps(layout, separators=(",", ":"), ensure_ascii=False))


APP_IDS = [
    ("org.waveos.AppStore.desktop", "org.waveos.Store.desktop"),
    ("org.waveos.Finder.desktop", "org.waveos.Files.desktop"),
]


def migrate_ids():
    for path in (CONFIG / "waveosdockrc", CONFIG / "mimeapps.list", DATA / "applications" / "mimeapps.list"):
        replace_in_file(path, APP_IDS)


# ---------------------------------------------------------------------------------------
# The apps' own settings and caches, kept under names from before the rename.

def move_setting(old, new):
    if not old.exists() and not old.is_symlink():
        return
    if old.is_dir() and not old.is_symlink():
        return
    new.parent.mkdir(parents=True, exist_ok=True)
    if new.exists() or new.is_symlink():
        old.unlink()
    else:
        os.replace(old, new)


def migrate_app_settings():
    settings = CONFIG / "waveos"
    move_setting(settings / "spotlight.conf", settings / "search.conf")
    move_setting(settings / "waveos-finder.conf", settings / "waveos-files.conf")
    move_setting(settings / "waveos-appstore.conf", settings / "waveos-store.conf")
    move_setting(CACHE / "waveos" / "appstore-updates", CACHE / "waveos" / "store-updates")
    for old_cache in (CACHE / "waveos" / "waveos-finder", CACHE / "waveos" / "waveos-appstore"):
        if old_cache.is_symlink():
            old_cache.unlink()
        elif old_cache.is_dir():
            shutil.rmtree(old_cache)


# ---------------------------------------------------------------------------------------
# The browser's style sheet and toolbar pictures were kept in files with other names in
# each Firefox profile.

def forget_old_browser_files():
    for root in (HOME / "snap" / "firefox" / "common" / ".mozilla" / "firefox", HOME / ".mozilla" / "firefox"):
        if not root.is_dir():
            continue
        for profile in root.iterdir():
            if not profile.is_dir() or profile.name in ("Crash Reports", "Pending Pings", "Profile Groups"):
                continue
            if not ((profile / "prefs.js").exists() or (profile / "times.json").exists()):
                continue
            chrome = profile / "chrome"
            old_folder = chrome / "waveos-safari"
            if old_folder.is_symlink():
                old_folder.unlink()
            elif old_folder.is_dir():
                shutil.rmtree(old_folder)
            for old_file in (chrome / "safari.css",):
                if old_file.is_file() or old_file.is_symlink():
                    old_file.unlink()


# ---------------------------------------------------------------------------------------
# The wallpaper: pictures that came with an older release are gone or renamed, and so are
# the screen savers that were downloaded from another maker's servers. A choice that named
# one goes, and the desktop picks the wallpaper that comes with WaveOS again.

OLD_WALLPAPER = "/usr/share/waveos/wallpapers/Tahoe/"
NEW_WALLPAPER = "/usr/share/waveos/wallpapers/Wave/"
OLD_STOCK = {
    "/usr/share/waveos/wallpapers/photos/Stag at Dusk.jpg",
    "/usr/share/waveos/wallpapers/photos/Stag in Tall Grass.jpg",
    "/usr/share/waveos/wallpapers/videos/Drone shot of Mont-rebei.mp4",
    "/usr/share/waveos/wallpapers/stills/Drone shot of Mont-rebei.mp4.jpg",
}
USER_WALLPAPERS = DATA / "waveos" / "wallpapers"
AERIAL_STILL = re.compile(r"[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}\.jpg")
# The screen savers that could be downloaded, by their ids: a picture of one may be left in
# the account's stills folder after its video was removed from the choices.
OLD_AERIALS = set("""
00BA71CD-2C54-415A-A68A-8358E677D750 4C108785-A7BA-422E-9C79-B0129F1D5550
C7AD3D0A-7EDF-412C-A237-B3C9D27381A1 F439B0A7-D18C-4B14-9681-6520E6A74FE9
27A37B0F-738D-4644-A7A4-E33E7A6C1175 2F72BC1E-3D76-456C-81EB-842EBA488C27
35693AEA-F8C4-4A80-B77D-C94B20A68956 6D6834A4-2F0F-479A-B053-7D4DC5CB8EB7
4F881F8B-A7D9-4FDB-A917-17BF6AC5A589 EB3F48E7-D30F-4079-858F-1A61331D5026
F604AF56-EA77-4960-AEF7-82533CC1A8B3 FE876489-CBD5-479B-A8F0-1B67F0741CEA
03EC0F5E-CCA8-4E0A-9FEC-5BD1CE151182 44166C39-8566-4ECA-BD16-43159429B52F
8C31B06F-91A4-4F7C-93ED-56146D7F48B9 B13D40FC-C033-436D-A197-185900EC3552
64D11DAB-3B57-4F14-AD2F-E59A9282FA44 73120738-3D8D-47E7-B6E9-8AAC4D352577
83C65C90-270C-4490-9C69-F51FE03D7F06 9680B8EB-CE2A-4395-AF41-402801F4D6A6
29BDF297-EB43-403A-8719-A78DA11A2948 7C643A39-C0B2-4BA0-8BC2-2EAA47CC580E
9C77AC8C-B23D-4ED9-ABD5-73D3CAD38317 F07CC61B-30FC-4614-BDAD-3240B61F6793
2B30E324-E4FF-4CC1-BA45-A958C2D2B2EC 72B4390D-DF1D-4D51-B179-229BBAEFFF2C
D5CFB2FF-5F8C-4637-816B-3E42FC1229B8 F390FE3B-FA61-483D-BADC-2447F89951BA
63C042F0-90EF-4A95-B7CC-CC9A64BF8421 AA5E82B9-289A-480C-A14B-242989107275
C6DC4E54-1130-44F8-AF6F-A551D8E8A181 FE8E1F9D-59BA-4207-B626-28E34D810D0A
009BA758-7060-4479-8EE8-FB9B40C8FB97 149E7795-DBDA-4F5D-B39A-14712F841118
8002C4C8-C611-4894-A068-3D3A3C03472A 840FE8E4-D952-4680-B1A7-AC5BACA2C1F8
92E48DE9-13A1-4172-B560-29B4668A87EE AB7FC3C3-8853-45CD-AB6E-89F0985C2922
BA4ECA11-592F-4727-9221-D2A32A16EB28 E5DB138A-F04E-4619-B896-DE5CB538C534
A837FA8C-C643-4705-AE92-074EFDD067F7 CE279831-1CA7-4A83-A97B-FF1E20234396
DD47D8E1-CB66-4C12-BFEA-2ADB0D8D1E2E DDE50C77-B7CB-4488-9EB1-D1B13BF21FFE
3BA0CFC7-E460-4B59-A817-B97F9EBB9B89 537A4DAB-83B0-4B66-BCD1-05E5DBB4A268
5C987900-AD53-469C-8210-CABBCCDDFCAE B1B5DDC5-73C8-4920-8133-BACCE38A08DE
4A3590EC-FF30-41E7-85FE-210FF6112917 4AD99907-9E76-408D-A7FC-8429FF014201
737E9E24-49BE-4104-9B72-F352DE1AD2BF CE9B5D5B-B6E7-47C5-8C04-59BF182E98FB
1088217C-1410-4CF7-BDE9-8F573A4DBCD9 3FFA2A97-7D28-49EA-AA39-5BC9051B2745
B2FC91ED-6891-4DEB-85A1-268B2B4160B6 EC3DC957-D4C2-4732-AACE-7D0C0F390EC8
3C4678E4-4D3D-4A40-8817-77752AEA62EB 876D51F4-3D78-4221-8AD2-F9E78C0FD9B9
E580E5A5-0888-4BE8-A4CA-F74A18A643C3 F88CDF4A-9681-4D1F-88FE-34F1A3C6A62B
687D03A2-18A5-4181-8E85-38F3A13409B9 7719B48A-2005-4011-9280-2F64EEC6FD91
8A51AAE4-6ED6-432B-A222-4081D1F29D24 E991AC0C-F272-44D8-88F3-05F44EDFE3AE
58C75C62-3290-47B8-849C-56A583173570 78911B7E-3C69-47AD-B635-9C2486F6301D
89B1643B-06DD-4DEC-B1B0-774493B0F7B7 94DAB450-A650-4DFC-99B2-A0F0D8AD6649
3716DD4B-01C0-4F5B-8DD6-DB771EC472FB 97447D85-960C-4B2A-A101-048284D95853
E556BBC5-D0A0-4DB1-AC77-BC76E4A526F4 EC67726A-8212-4C5E-83CF-8412932740D2
47BC0599-72E7-43C4-8BE1-CBCE2432E2A5 6143116D-03BB-485E-864E-A8CF58ACF6F1
87060EC2-D006-4102-98CC-3005C68BB343 F5804DD6-5963-40DA-9FA0-39C0C6E6DEF9
52ACB9B8-75FC-4516-BC60-4550CFF3B661 58754319-8709-4AB0-8674-B34F04E7FFE2
6324F6EB-E0F1-468F-AC2E-A983EBDDD53B 82175C1F-153C-4EC8-AE37-2860EA828004
12318CCB-3F78-43B7-A854-EFDCCE5312CD 581A4F1A-2B6D-468C-A1BE-6F473F06D10B
7F4C26C2-67C2-4C3A-8F07-8A7BF6148C97 97C3047F-ED39-472C-9778-CABF25D8682D
2F17FCCE-6CCA-4AFA-A08A-C50BF9812DA5 81337355-E156-4242-AAF4-711768D30A54
A5AAFF5D-8887-42BB-8AFD-867EF557ED85 0FA98CA1-0005-4C98-8DCF-8BE7A6B159CE
640DFB00-FBB9-45DA-9444-9F663859F4BC 3E94AE98-EAF2-4B09-96E3-452F46BC114E
D759828B-4BAB-456B-AD75-225BA238F925 097CA871-A1C2-40F7-97F0-EFAABF555BBC
85CE77BF-3413-4A7B-9B0F-732E96229A73 DE851E6D-C2BE-4D9F-AB54-0F9CE994DC51
EE01F02D-1413-436C-AB05-410F224A5B7B 8A57476A-E177-4AAD-B317-643F681584E1
EE533FBD-90AE-419A-AD13-D7A60E2015D6 024891DE-B7F6-4187-BFE0-E6D237702EF0
7530C83C-8F7B-42C6-BB71-5FA2ED070BEC A168628E-11EE-4456-AD66-E7E3E47D1B21
C8559883-6F3E-4AF2-8960-903710CD47B7 15A8BC97-45AC-45DC-9AF9-313808C578BC
E99FA658-A59A-4A2D-9F3B-58E7BDC71A9A B6461ECC-44F5-4BC9-877F-484A605D0D10
473C2FDC-0B75-497A-B1FE-AA1863C9C885 E334A6D2-7145-47C8-9B00-C20DED08B2D5
C3C48B18-E4AE-4A62-877D-0B0D74CDC9E0 12718607-0FE6-4B8C-B571-A320CDD67897
8ACF5D77-B22C-416F-B12A-72FB35E2834F CF6347E2-4F81-4410-8892-4830991B6C5A
5929F26F-992D-4729-AFCC-BCDF23D15C32 100858D2-FE01-4B70-8E2D-3FCF20AFE6B5
B004358B-5A27-42E5-B49E-93FC100B2371 E487C6EF-B3FB-427B-A2BE-8CBA60F902F0
1A17ED86-9E0D-4DF2-8CF3-5AB5DB67A348 E5799A24-1949-4E66-A17B-B5EB05F28C5D
4E9FE515-65B1-4677-B1A0-CAB75BDA1480 DAD82DCE-F3AE-4AEC-8A79-1694D412FC0A
E5D58CC2-3C52-4206-9DA2-427DC88B5896 2F52E34C-39D4-4AB1-9025-8F7141FAA720
B8F204CE-6024-49AB-85F9-7CA2F6DCD226 044AD56C-A107-41B2-90CC-E60CCACFBCF5
20633C28-FF90-4C54-B828-BB7F1669F7B4 258A6797-CC13-4C3A-AB35-4F25CA3BF474
F9F918CD-E15F-4F01-A326-84A44650C5C9 25A6CFB2-3570-4448-B114-244A4E454B7A
E540DEE6-4C40-42C8-9CCC-D4CB0FAD7D7B AE0115AE-C53B-4DB9-B12F-CA4B7B630CC9
A63179A7-BC32-4307-89F0-112694889A03 DD266E1F-5DF2-4CDB-A2EB-26CE35664657
8D04D70F-738B-441D-8D43-AF46B2BF8062 81CA5ACD-E682-4D8B-A948-0F147EB6ED4F
E54D5AFE-F362-4D48-A20D-F2C21D2B5330 8590D0C5-E344-4FAC-A39A-FD7BC652AEDA
A92E4A3F-9BFC-4772-B3A7-025B54AB1D3D 12E0343D-2CD9-48EA-AB57-4D680FB6D0C7
22162A9B-DB90-4517-867C-C676BC3E8E95 9CCB8297-E9F5-4699-AE1F-890CFBD5E29C
D7950C0A-27B9-4034-AB5B-EDB89D41341A E161929C-0819-4BC2-8359-550C081C7D54
4109D42A-D717-46A7-A9A2-FE53A82B25C0 0C747C29-4BF8-43F6-A5CC-2E012E555341
F9518D54-04A7-4793-8666-CFC114D73CE5 3954A7C4-51EC-4ABC-ABA3-6757AC91C7CF
B876B645-3955-420E-99DF-60139E451CF3 D5E76230-81A3-4F65-A1BA-51B8CADED625
F0236EC5-EE72-4058-A6CE-1F7D2E8253BF 3D729CFC-9000-48D3-A052-C5BD5B7A6842
499995FA-E51A-4ACE-8DFD-BDF8AFF6C943 82BD33C9-B6D2-47E7-9C42-AA3B7758921A
001C94AE-2BA4-4E77-A202-F7DE60E8B1C8 AFA22C08-A486-4CE8-9A13-E355B6C38559
D8C8FC8B-9D11-4803-944F-DF284B35FE58 94383DC9-59D3-43EC-9E8E-A783DA633E06
C42AADA1-9110-472A-BF86-B1EF306DA846 DD7690D7-1B94-4FAA-910C-993C182B6874
""".split())


def remember(choice, clean):
    file = choice.get("file")
    if isinstance(file, str) and ("/waveos/wallpapers/aerials/" in file or file in OLD_STOCK):
        clean["playback"].add(Path(file).name)
    still = choice.get("still")
    if isinstance(still, str):
        path = Path(still)
        if path.parent == USER_WALLPAPERS / "stills" and AERIAL_STILL.fullmatch(path.name):
            clean["stills"].add(path)


def fix_choice(choice, clean):
    """(choice now, changed, dropped)."""
    if not isinstance(choice, dict) or not choice:
        return choice, False, False
    kind = choice.get("kind")
    paths = [choice.get(key) for key in ("light", "dark", "file", "still") if isinstance(choice.get(key), str)]
    if kind == "aerial" or any("/waveos/wallpapers/aerials/" in path for path in paths):
        remember(choice, clean)
        return None, False, True
    item = dict(choice)
    changed = False
    for key in ("light", "dark", "file", "still"):
        value = item.get(key)
        if isinstance(value, str) and OLD_WALLPAPER in value:
            item[key] = value.replace(OLD_WALLPAPER, NEW_WALLPAPER)
            changed = True
    # Only the wallpaper that came with the system was renamed; a photo or video of the
    # account's own that happens to be called Tahoe keeps its name.
    if item.get("name") == "Tahoe" and (kind == "dynamic" or changed):
        item["name"] = "Wave"
        changed = True
    if item.get("file") in OLD_STOCK:
        remember(choice, clean)
        return None, False, True
    return item, changed, False


def migrate_wallpaper():
    clean = {"playback": set(), "stills": set()}
    aerials = USER_WALLPAPERS / "aerials"
    if aerials.is_symlink():
        aerials.unlink()
    elif aerials.is_dir():
        shutil.rmtree(aerials)

    stills = USER_WALLPAPERS / "stills"
    for aerial in sorted(OLD_AERIALS):
        clean["playback"].add(aerial + ".mov")
        if stills.is_dir():
            still = stills / (aerial + ".jpg")
            if still.is_file() or still.is_symlink():
                still.unlink()

    path = CONFIG / "waveos" / "wallpaper.json"
    text = read(path)
    if text is not None:
        try:
            settings = json.loads(text)
        except ValueError:
            settings = None
        if isinstance(settings, dict):
            changed = False
            if "choice" in settings and isinstance(settings["choice"], dict) and settings["choice"]:
                fixed, fix_changed, dropped = fix_choice(settings["choice"], clean)
                if dropped:
                    settings["choice"] = {}
                    changed = True
                elif fix_changed:
                    settings["choice"] = fixed
                    changed = True
            spaces = settings.get("spaces")
            if isinstance(spaces, dict):
                for space in list(spaces):
                    fixed, fix_changed, dropped = fix_choice(spaces[space], clean)
                    if dropped:
                        del spaces[space]
                        changed = True
                    elif fix_changed:
                        spaces[space] = fixed
                        changed = True
            if changed:
                write(path, json.dumps(settings, separators=(",", ":"), ensure_ascii=False))

    if clean["stills"]:
        for still in clean["stills"]:
            if still.is_file() or still.is_symlink():
                still.unlink()
    playback = USER_WALLPAPERS / "playback"
    if clean["playback"] and playback.is_dir():
        for entry in list(playback.iterdir()):
            for base in clean["playback"]:
                if (entry.name == base + ".mp4" or entry.name.startswith(base + ".json")
                        or entry.name.startswith(base + ".partial")):
                    if entry.is_dir() and not entry.is_symlink():
                        shutil.rmtree(entry)
                    else:
                        entry.unlink()
                    break


def main(argv=None):
    arguments = sys.argv[1:] if argv is None else argv
    if arguments == ["--hot-corners"]:
        migrate_hot_corners()
        return 0
    migrate_shortcuts()
    migrate_shell_settings()
    migrate_control_center()
    migrate_hot_corners()
    migrate_ids()
    migrate_app_settings()
    forget_old_browser_files()
    migrate_wallpaper()
    return 0


if __name__ == "__main__":
    sys.exit(main())
