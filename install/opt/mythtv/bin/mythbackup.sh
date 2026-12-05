#!/bin/bash
# Backup mythtv
# run with nohup - output goes to scripts directory

set -e
. /etc/opt/mythtv/mythtv.conf
scriptname=`readlink -e "$0"`
scriptpath=`dirname "$scriptname"`
scriptname=`basename "$scriptname" .sh`
exec 1>>$LOGDIR/${scriptname}.log
exec 2>&1
date

if [[ `id -nu` != mythtv ]] ; then
    echo "ERROR This must run under mythtv user"
    exit 2
fi

# MYTHBACKUPDIR example - /srv/mythbackup
mount -v $MYTHBACKUPDIR || true
sleep 1
if ! mountpoint $MYTHBACKUPDIR ; then
    echo "ERROR Unable to mount $MYTHBACKUPDIR"
    exit 2
fi

if [[ ! -d "$LINKSDIR" ]] ; then
    mkdir -p "$LINKSDIR"
    chgrp mythtv "$LINKSDIR"
    chmod g+ws "$LINKSDIR"
fi

rm -rf "$LINKSDIR"/backup
mkdir -p "$LINKSDIR"/backup

. $scriptpath/getconfig.sh
mysqlcmd="mysql --user=$DBUserName --password=$DBPassword --host=$DBHostName $DBName"

# ROAM_GROUPS - example "'Peter','Default','Chicago'"
echo "SELECT basename FROM recorded" | \
        $mysqlcmd > /tmp/files$$.txt

# NOTE THIS ONLY WORKS IF RECORDING DIRECTORIES AND FILES HAVE NO SPACES IN THE NAMES
while read -r filename ; do
    # fullfilename=`find "$VIDEODIR" -name "$filename" -o -name "$filename.*" 2>/dev/null` || true
    fullfilename=`ls "$VIDEODIR"/video*/recordings/"$filename" \
        "$VIDEODIR"/video*/recordings/"$filename".* 2>/dev/null` || true
    if [[ "$fullfilename" != "" ]] ; then
        ln -s $fullfilename "$LINKSDIR"/backup/
    fi
done < /tmp/files$$.txt

otherdirs="
artwork
banners
coverart
dbbackup
fanart
screenshots
trailers
videos"

ionice -c3 -p$$

# Remove any files on output not owned by mythtv
find $MYTHBACKUPDIR -not -path "$MYTHBACKUPDIR/.*" -not -user mythtv -type f -print0 | xargs -0 rm -fv

mkdir -p $MYTHBACKUPDIR/recordings
rsync -vLdpt --size-only --chmod=g+w --delete-before "$LINKSDIR"/backup/ $MYTHBACKUPDIR/recordings/

mkdir -p $MYTHBACKUPDIR/channels
# CHANNEL_ICON_DIR example /home/mythtv/.mythtv/channels
rsync -vdpt --size-only --chmod=g+w --delete-before "$CHANNEL_ICON_DIR"/ $MYTHBACKUPDIR/channels/

for subdir in $otherdirs ; do
    mkdir -p $MYTHBACKUPDIR/$subdir
    dirnames=`find "$VIDEODIR" -name $subdir -type d 2>/dev/null` || true
    found=N
    for dirname in $dirnames ; do
        if [[ "$dirname" != ""  && `ls -A "$dirname"` != "" ]] ; then
            if [[ "$found" == Y ]] ; then
                echo ERROR Duplicate directories $subdir
                exit 99
            fi
            #~ to leave out a directory, do this plus delete from DB
            #~ --exclude 'Movies' --delete-excluded
            rsync -vrpt --size-only --chmod=g+w --delete-before  \
                "$dirname"/ $MYTHBACKUPDIR/$subdir/
            found=Y
        fi
    done
done

# Copy comskip parameters
mkdir -p $MYTHBACKUPDIR/etc
cp -fv /etc/opt/mythtv/comskip_shows.txt $MYTHBACKUPDIR/etc/

umount -v $MYTHBACKUPDIR || true
