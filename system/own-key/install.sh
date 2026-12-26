#!/bin/sh
# Gives a computer installed from a disc image of WaveOS up to 0.9.87 a key of its own, once. The
# key that servers show one another where nothing better is set up (Ubuntu's ssl-cert) was in the
# image, the same on every computer and known to whoever has the disc. Images have none now, and
# Ubuntu's ssl-cert.service makes one at the first start. Any other key is left alone: one made
# on the computer, by it or by its owner. Run as root.
set -eu

key=/etc/ssl/private/ssl-cert-snakeoil.key
certificate=/etc/ssl/certs/ssl-cert-snakeoil.pem
# The sums of the images' keys: up to 0.9.85, and 0.9.87.
IMAGES="c6ac48aa23a0be366594ad4a0c41d3de7b7c327e0000d80ea59a697157bad809 43555134229f777824da4519aca140b94293f4a2614c44306ced7794eb584881"

[ -f "$key" ] && [ -x /usr/sbin/make-ssl-cert ] || exit 0
sum=$(sha256sum < "$key")
case " $IMAGES " in
    *" ${sum%% *} "*) ;;
    *) exit 0 ;;
esac

# The names programs find the old certificate by.
for link in /etc/ssl/certs/*.[0-9]; do
    [ "$(readlink "$link" 2> /dev/null || true)" != ssl-cert-snakeoil.pem ] || rm -f "$link"
done
if ! /usr/sbin/make-ssl-cert generate-default-snakeoil --force-overwrite; then
    # Without one, ssl-cert.service makes it at the next start. An update does not stop for it.
    rm -f "$key" "$certificate"
    echo "The computer's own key could not be made now, and is made at the next start" >&2
fi
