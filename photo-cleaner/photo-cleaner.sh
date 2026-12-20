#!/bin/bash
# Photo Cleaner helper – originals are never modified.
# Cleaned copies go to ~/Documents/Zecer Tools.

set -u

export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
EXIFTOOL="$(command -v exiftool || true)"
FFMPEG="$(command -v ffmpeg || true)"
OUTDIR="${HOME}/Documents/Zecer Tools"
LISTFILE="${1:-}"

if [[ -z "$LISTFILE" || ! -f "$LISTFILE" ]]; then
	echo "FATAL: missing file list" >&2
	exit 1
fi
if [[ -z "$EXIFTOOL" ]]; then
	echo "FATAL: exiftool is not installed (brew install exiftool)" >&2
	exit 1
fi
if [[ -z "$FFMPEG" ]]; then
	echo "FATAL: ffmpeg is not installed (brew install ffmpeg)" >&2
	exit 1
fi

mkdir -p "$OUTDIR" || {
	echo "FATAL: could not create $OUTDIR" >&2
	exit 1
}
OUTDIR_REAL="$(cd "$OUTDIR" && pwd -P)"

cleaned=0
skipped=0
errors=()

is_photo() {
	local ext="${1##*.}"
	ext="$(printf '%s' "$ext" | tr '[:upper:]' '[:lower:]')"
	case "$ext" in
		jpg|jpeg|jpe|heic|heif|png|tif|tiff|webp|dng|gif|bmp) return 0 ;;
		*) return 1 ;;
	esac
}

is_video() {
	local ext="${1##*.}"
	ext="$(printf '%s' "$ext" | tr '[:upper:]' '[:lower:]')"
	case "$ext" in
		mp4|mov|m4v) return 0 ;;
		*) return 1 ;;
	esac
}

unique_dest() {
	local base="$1"
	local dest="${OUTDIR}/${base}"
	if [[ ! -e "$dest" ]]; then
		printf '%s' "$dest"
		return
	fi
	local stem ext n
	if [[ "$base" == *.* && "$base" != .* ]]; then
		stem="${base%.*}"
		ext=".${base##*.}"
	else
		stem="$base"
		ext=""
	fi
	n=1
	while [[ -e "${OUTDIR}/${stem}-${n}${ext}" ]]; do
		n=$((n + 1))
	done
	printf '%s' "${OUTDIR}/${stem}-${n}${ext}"
}

inside_outdir() {
	local real
	real="$(cd "$(dirname "$1")" && pwd -P)/$(basename "$1")"
	[[ "$real" == "$OUTDIR_REAL"/* ]]
}

clean_photo() {
	local src="$1"
	local base dest
	base="$(basename "$src")"
	dest="$(unique_dest "$base")"
	if "$EXIFTOOL" -m -all= -tagsfromfile @ -Orientation -ColorSpaceTags -ICC_Profile -o "$dest" -- "$src" >/dev/null; then
		if [[ -s "$dest" ]]; then
			cleaned=$((cleaned + 1))
		else
			rm -f "$dest"
			errors+=("${base}: empty output")
		fi
	else
		rm -f "$dest"
		errors+=("${base}: could not strip photo metadata")
	fi
}

clean_video() {
	local src="$1"
	local base dest
	base="$(basename "$src")"
	dest="$(unique_dest "$base")"
	if "$FFMPEG" -y -loglevel error -i "$src" -map 0 -map_metadata -1 -c copy -movflags +faststart "$dest"; then
		# Second pass on the copy only, to drop leftover QuickTime/GPS atoms.
		"$EXIFTOOL" -m -overwrite_original \
			-GPS:all= \
			-Keys:GPSCoordinates= -UserData:GPSCoordinates= -ItemList:GPSCoordinates= \
			-Keys:LocationName= -Keys:LocationBody= \
			-UserData:LocationInformation= \
			-QuickTime:GPSCoordinates= \
			'-com.apple.quicktime.location.ISO6709=' \
			'-com.apple.quicktime.location.name=' \
			'-com.apple.quicktime.location.accuracy.horizontal=' \
			-- "$dest" >/dev/null 2>&1 || true
		if [[ -s "$dest" ]]; then
			cleaned=$((cleaned + 1))
		else
			rm -f "$dest"
			errors+=("${base}: empty output")
		fi
	else
		rm -f "$dest"
		errors+=("${base}: could not strip video metadata")
	fi
}

process_file() {
	local f="$1"
	[[ -f "$f" ]] || return 0
	local name
	name="$(basename "$f")"
	[[ "$name" == .* ]] && return 0
	if inside_outdir "$f"; then
		return 0
	fi
	if is_photo "$f"; then
		clean_photo "$f"
	elif is_video "$f"; then
		clean_video "$f"
	else
		skipped=$((skipped + 1))
	fi
}

process_path() {
	local p="$1"
	p="${p%/}"
	if [[ -d "$p" ]]; then
		local f
		while IFS= read -r -d '' f; do
			process_file "$f"
		done < <(find "$p" -type f ! -name '.*' -print0)
	elif [[ -f "$p" ]]; then
		process_file "$p"
	fi
}

while IFS= read -r p || [[ -n "${p:-}" ]]; do
	[[ -z "$p" ]] && continue
	process_path "$p"
done < "$LISTFILE"

echo "CLEANED=${cleaned}"
echo "SKIPPED=${skipped}"
echo "ERRORS=${#errors[@]}"
if (( ${#errors[@]} > 0 )); then
	printf '%s\n' "${errors[@]}"
fi
exit 0
