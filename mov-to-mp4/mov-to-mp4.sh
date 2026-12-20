#!/bin/bash
# MOV to MP4 helper – originals are never modified.
# Each .mov is converted to an H.264 + AAC .mp4 saved in ~/Documents/Zecer Tools,
# with location, camera and device metadata removed.

set -u
export PATH="/usr/bin:/bin:/usr/sbin:/sbin:/opt/homebrew/bin:/usr/local/bin"

AVCONVERT="/usr/bin/avconvert"
FFMPEG="$(command -v ffmpeg || true)"
FFPROBE="$(command -v ffprobe || true)"
EXIFTOOL="$(command -v exiftool || true)"
OUTDIR="${HOME}/Documents/Zecer Tools"
LISTFILE="${1:-}"

if [[ -z "$LISTFILE" || ! -f "$LISTFILE" ]]; then
	echo "FATAL: missing file list" >&2
	exit 1
fi
if [[ ! -x "$AVCONVERT" && ! -x "$FFMPEG" ]]; then
	echo "FATAL: neither avconvert nor ffmpeg is available" >&2
	exit 1
fi

mkdir -p "$OUTDIR" || {
	echo "FATAL: could not create $OUTDIR" >&2
	exit 1
}
OUTDIR_REAL="$(cd "$OUTDIR" && pwd -P)"

converted=0
skipped=0
errors=()
outputs=()

is_mov() {
	local ext="${1##*.}"
	ext="$(printf '%s' "$ext" | tr '[:upper:]' '[:lower:]')"
	[[ "$ext" == "mov" ]]
}

# Pick a free name in the Zecer Tools folder: clip.mp4, clip-1.mp4, clip-2.mp4 …
unique_dest() {
	local src="$1"
	local dir stem n
	dir="$OUTDIR"
	stem="$(basename "$src")"
	stem="${stem%.*}"
	if [[ ! -e "${dir}/${stem}.mp4" ]]; then
		printf '%s' "${dir}/${stem}.mp4"
		return
	fi
	n=1
	while [[ -e "${dir}/${stem}-${n}.mp4" ]]; do
		n=$((n + 1))
	done
	printf '%s' "${dir}/${stem}-${n}.mp4"
}

probe() {
	# probe <file> <stream selector> <entry>
	"$FFPROBE" -v error -select_streams "$2" -show_entries "$3" -of default=nw=1:nk=1 "$1" 2>/dev/null | head -1
}

ffmpeg_encode() {
	# ffmpeg_encode <in> <out>
	"$FFMPEG" -y -loglevel error -i "$1" \
		-map 0:v:0 -map 0:a:0? -map_metadata -1 -map_metadata:s:v -1 -map_metadata:s:a -1 -map_chapters -1 \
		-c:v libx264 -preset slow -crf 18 -pix_fmt yuv420p -profile:v high \
		-c:a aac -b:a 192k -movflags +faststart -f mp4 "$2"
}

convert_one() {
	local src="$1"
	local base dir dest tmp tmpbase log vcodec acodec pix ok=0
	base="$(basename "$src")"
	dir="$OUTDIR"

	tmpbase="$(mktemp "${dir}/.mov-to-mp4.XXXXXX")" || {
		errors+=("${base}: could not create a temporary file in $OUTDIR")
		return
	}
	# avconvert needs a proper .mp4 extension on the output file.
	tmp="${tmpbase}.mp4"
	mv -f "$tmpbase" "$tmp"
	log="${tmpbase}.log"

	# Apple's own converter: H.264 High + AAC, tone-maps HDR/Dolby Vision,
	# bakes in the rotation, writes fast-start and strips privacy-sensitive metadata.
	if [[ -x "$AVCONVERT" ]] && "$AVCONVERT" --source "$src" --preset PresetHighestQuality --output "$tmp" --replace >"$log" 2>&1 && [[ -s "$tmp" ]]; then
		ok=1
	elif [[ -n "$FFMPEG" && -x "$FFMPEG" ]]; then
		# Fallback: ffmpeg.
		ffmpeg_encode "$src" "$tmp" >>"$log" 2>&1 && [[ -s "$tmp" ]] && ok=1
	fi

	if (( ! ok )); then
		rm -f "$tmp" "$log"
		errors+=("${base}: conversion failed")
		return
	fi

	# Make sure the result is H.264, 8-bit 4:2:0, with AAC or no audio.
	if [[ -n "$FFPROBE" && -x "$FFPROBE" ]]; then
		vcodec="$(probe "$tmp" v:0 stream=codec_name)"
		pix="$(probe "$tmp" v:0 stream=pix_fmt)"
		acodec="$(probe "$tmp" a:0 stream=codec_name)"
		if [[ "$vcodec" != "h264" || "$pix" != "yuv420p" || ( -n "$acodec" && "$acodec" != "aac" ) ]]; then
			local fix="${tmp}.fix.mp4"
			if [[ -n "$FFMPEG" && -x "$FFMPEG" ]] && ffmpeg_encode "$tmp" "$fix" >>"$log" 2>&1 && [[ -s "$fix" ]]; then
				mv -f "$fix" "$tmp"
			fi
			rm -f "$fix"
			vcodec="$(probe "$tmp" v:0 stream=codec_name)"
			if [[ "$vcodec" != "h264" ]]; then
				rm -f "$tmp" "$log"
				errors+=("${base}: output is not H.264")
				return
			fi
		fi

		# Final metadata sweep on the MP4 only (stream copy, no quality loss).
		local clean="${tmp}.clean.mp4"
		if "$FFMPEG" -y -loglevel error -i "$tmp" \
			-map 0:v:0 -map 0:a:0? -map_metadata -1 -map_metadata:s:v -1 -map_metadata:s:a -1 -map_chapters -1 \
			-c copy -movflags +faststart -f mp4 "$clean" >>"$log" 2>&1 && [[ -s "$clean" ]]; then
			mv -f "$clean" "$tmp"
		fi
		rm -f "$clean"
	fi

	if [[ -n "$EXIFTOOL" && -x "$EXIFTOOL" ]]; then
		"$EXIFTOOL" -m -overwrite_original -api LargeFileSupport=1 \
			-QuickTime:all= -Keys:all= -UserData:all= -ItemList:all= -GPS:all= -XMP:all= \
			-- "$tmp" >/dev/null 2>&1 || true
		rm -f "${tmp}_original"
	fi

	# Save in the Zecer Tools folder without ever overwriting an existing file.
	dest="$(unique_dest "$src")"
	if [[ -e "$dest" ]] || ! mv -n "$tmp" "$dest" || [[ -e "$tmp" ]]; then
		dest="$(unique_dest "$src")"
		if [[ -e "$dest" ]] || ! mv -n "$tmp" "$dest" || [[ -e "$tmp" ]]; then
			rm -f "$tmp" "$log"
			errors+=("${base}: could not save the MP4")
			return
		fi
	fi
	chmod 644 "$dest" 2>/dev/null || true
	converted=$((converted + 1))
	outputs+=("$dest")
	rm -f "$log"
}

inside_outdir() {
	local real
	real="$(cd "$(dirname "$1")" && pwd -P)/$(basename "$1")"
	[[ "$real" == "$OUTDIR_REAL"/* ]]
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
	if is_mov "$f"; then
		convert_one "$f"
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

echo "CONVERTED=${converted}"
echo "SKIPPED=${skipped}"
if (( ${#outputs[@]} > 0 )); then
	printf 'OUTPUT=%s\n' "${outputs[@]}"
fi
echo "ERRORS=${#errors[@]}"
if (( ${#errors[@]} > 0 )); then
	printf '%s\n' "${errors[@]}"
fi
exit 0
