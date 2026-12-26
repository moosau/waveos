# Files

## Checked by run.py

- `files.open` Files opens a folder in a window with the folder's name, puts its menus in the menu bar, and closes with its window.
- `files.rename` A file renamed with File > Rename has the new name on the disk, keeps its extension and its contents.
- `files.new-folder` File > New Folder makes "untitled folder", ready to be named; the name typed is its name on the disk.
- `files.duplicate` File > Duplicate puts "a copy.txt" beside "a.txt".
- `files.copy-paste` A file copied and pasted into another folder is in both. (Only with --clipboard.)
- `files.trash` A file moved to the Trash leaves its folder and is in the Trash; Undo brings it back.
- `files.views` Icons, List, Columns and Gallery can each be chosen, and the menu ticks the one shown.
- `files.new-window` Control-N opens a second window; Control-W closes only that one.

## By hand

- Dragging a file onto a folder, a sidebar row and another window moves it there.
  How: Make two folders and a file under ~/Documents/waveos-try, drag with the pointer, look at the disk with ls after each.
- Space shows Quick Look of the chosen file; the arrows go to the next; Space or Escape closes it.
  How: Choose a picture, a PDF and a text file in turn: what is shown must be the file, whole and sharp.
- Searching finds a file by part of its name, and says so when there is none.
  How: Control-F, type part of a name you know is there, then a word that is nowhere.
- A large file is copied whole, and Files can be used meanwhile.
  How: Make a 2 GB file with fallocate, copy it to another folder, compare the two with cmp.
- Text, icons and the chosen row are easy to read in all four views, light and dark.
  How: Look; long names must be cut with an ellipsis, never overlap.
