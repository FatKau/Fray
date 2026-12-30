#!/usr/bin/env bash
# Writes the neon theme's placeholder art. Run from the project folder. Overwrites what it made before.
N=themes/neon
K='#0a0618'; CY='#22e8ff'; MG='#ff2bd6'; W='#eafcff'
svg(){ local f=$1 w=$2 h=$3; shift 3; { printf '<svg xmlns="http://www.w3.org/2000/svg" width="%s" height="%s" viewBox="0 0 %s %s">' $w $h $w $h; printf '%s' "$@"; printf '</svg>\n'; } > "$f"; }
p(){ printf '<path d="%s" fill="%s" stroke="%s" stroke-width="%s" stroke-linejoin="round" stroke-linecap="round"/>' "$1" "${2:-none}" "${3:-none}" "${4:-0}"; }
r(){ printf '<rect x="%s" y="%s" width="%s" height="%s" fill="%s" fill-opacity="%s"/>' $1 $2 $3 $4 "$5" "${6:-1}"; }
c(){ printf '<circle cx="%s" cy="%s" r="%s" fill="%s" fill-opacity="%s"/>' $1 $2 $3 "$4" "${5:-1}"; }
glow(){ p "$1" none "$2" 14 | sed 's/stroke-width/stroke-opacity="0.28" stroke-width/'; p "$1" none "$2" "${3:-4}"; }

# --- Map tiles and skyline ---
svg $N/arenas/block_denim.svg 192 192 "$(r 0 0 192 192 '#1a1138')" "$(p 'M2 2H190V190H2Z' none '#4b3a8c' 4)" "$(p 'M2 3H190' none "$CY" 5)"
svg $N/arenas/ledge_ribbon.svg 96 28 "$(r 0 2 96 22 '#22103c')" "$(r 0 2 96 6 "$MG")" "$(r 0 8 96 3 "$MG" 0.35)" "$(p 'M8 18H40M56 18H88' none '#7a3aa8' 4)"

# --- Effects, pickups, gadgets ---
svg $N/fx/shot.svg 64 64 "$(c 32 32 30 '#fff' 0.18)" "$(p 'M10 32C16 18 52 20 58 32C52 44 16 46 10 32Z' '#fff')"
hex='M48 6L84 27V69L48 90L12 69V27Z'
pick(){ svg $N/pickups/$1.svg 96 96 "$(p "$hex" '#140a2c' "$2" 6)" "$(glow "$3" "$W" 7)"; }
pick heal '#7df9ff' 'M48 30V66M30 48H66'
pick damage '#ff4f9a' 'M48 68V30M34 44L48 30L62 44'
pick rapid '#ff9be8' 'M30 32L46 48L30 64M50 32L66 48L50 64'
pick shield "$CY" 'M48 26L68 34C68 54 62 62 48 70C34 62 28 54 28 34Z'
pick chain '#b46bff' 'M56 24L34 52H50L40 72L64 42H48Z'
svg $N/arenas/spring.svg 96 40 "$(p 'M6 40L18 20H78L90 40Z' '#1b1236' "$CY" 4)" "$(r 20 10 56 8 "$MG")" "$(p 'M36 34L48 24L60 34' none "$W" 5)"
svg $N/arenas/portal.svg 128 128 "$(c 64 64 58 '#0a0618' 0.92)" "$(glow 'M64 6A58 58 0 1 1 63 6Z' '#fff' 8)" "$(p 'M64 24A40 40 0 0 1 104 64M64 104A40 40 0 0 1 24 64' none '#fff' 6)" "$(p 'M64 44A20 20 0 1 1 44 64' none '#fff' 5)"

# --- Attachments that show which patches a fighter has. Body ones share the 256 body canvas. ---
M=$N/mods
m(){ local f=$1; shift; svg $M/$f.svg 256 256 "$@"; }
gun(){ local f=$1; shift; svg $M/$f.svg 128 64 "$@"; }
m rocket "$(p 'M182 84V48L194 32L206 48V84Z' '#4a4668' "$K" 4)" "$(r 182 56 24 8 '#ff4f9a')"
m tesla "$(p 'M64 96V58' none '#8a86a8' 8)" "$(c 64 52 13 "$CY")" "$(c 64 52 22 "$CY" 0.25)" "$(p 'M76 50L92 40L88 56L104 48' none "$W" 3)"
m vents "$(p 'M70 120L40 104V124ZM70 148L36 142V160Z' '#ff4fd8' "$K" 3)" "$(c 40 114 10 '#ff9be8' 0.6)" "$(c 36 151 10 '#ff9be8' 0.6)"
m plate "$(p 'M94 138H162L152 170L128 180L104 170Z' '#8f95b5' "$K" 5)" "$(p 'M108 150H148' none "$W" 4)"
m pads "$(p 'M46 118C44 86 78 78 92 96L84 122Z' '#777c9e' "$K" 5)" "$(p 'M210 118C212 86 178 78 164 96L172 122Z' '#777c9e' "$K" 5)"
m antenna "$(p 'M160 72L176 22' none '#8a86a8' 6)" "$(c 176 22 9 '#ff4f9a')" "$(p 'M158 26A24 24 0 0 1 184 4' none '#ff4f9a' 3)"
m spikes "$(p 'M74 92L40 68L68 114ZM74 130L32 128L72 150ZM182 92L216 68L188 114ZM182 130L224 128L184 150Z' '#cfd3ea' "$K" 4)"
m core "$(c 128 152 18 '#7df9ff' 0.3)" "$(c 128 152 10 '#7df9ff')"
m emitter "$(p 'M104 66H152L144 50H112Z' '#4a4668' "$K" 4)" "$(glow 'M96 40Q128 14 160 40' "$CY" 5)"
m fangs "$(p 'M108 128L114 142L120 128ZM136 128L142 142L148 128Z' '#ff2b4e')"
m drone "$(c 214 70 16 '#4a4668')" "$(c 214 70 6 '#ff9be8')" "$(p 'M192 54H236' none "$W" 4)"
m tank "$(p 'M52 110H72V168H52Z' '#3a6a9a' "$K" 4)" "$(r 56 124 12 30 "$CY" 0.8)"
m thrust "$(p 'M84 196L96 236L108 196ZM148 196L160 236L172 196Z' '#ff4fd8')" "$(p 'M90 196L96 218L102 196ZM154 196L160 218L166 196Z' '#ffe3f8')"
gun barrel "$(p 'M104 29H128V37H104Z' '#cfd3ea' "$K" 3)"
gun muzzle "$(p 'M100 20H126V46H100Z' '#6b6788' "$K" 4)" "$(r 118 26 8 14 '#ff4fd8')"
gun triple "$(p 'M90 18L126 10M90 48L126 56' none '#cfd3ea' 7)"
gun drum "$(c 62 50 13 '#6b6788')" "$(c 62 50 5 "$MG")"
gun orb "$(c 116 33 11 "$MG" 0.4)" "$(c 116 33 6 "$W")"
cat > $N/mods.json <<'J'
{
	"popper": {"art": "rocket", "on": "body"}, "static_cling": {"art": "tesla", "on": "body"}, "hot_iron": {"art": "vents", "on": "back"},
	"extra_stuffing": {"art": "plate", "on": "body"}, "double_lined": {"art": "pads", "on": "body"}, "magnet_pin": {"art": "antenna", "on": "back"},
	"loose_pins": {"art": "spikes", "on": "back"}, "self_mending": {"art": "core", "on": "body"}, "big_quilt": {"art": "emitter", "on": "body"},
	"bobbin_thief": {"art": "fangs", "on": "face"}, "magpie": {"art": "drone", "on": "body"}, "sticky_tape": {"art": "tank", "on": "back"},
	"spring_heel": {"art": "thrust", "on": "back"}, "sharp_needle": {"art": "barrel", "on": "gun"}, "heavy_button": {"art": "muzzle", "on": "gun"},
	"wide_stitch": {"art": "triple", "on": "gun"}, "sewing_machine": {"art": "drum", "on": "gun"}, "big_button": {"art": "orb", "on": "gun"}
}
J

# --- Unlockable skins, recoloured ---
for f in content/cosmetics/*.svg; do
	sed -e "s/#1d1226/$K/g" -e "s/#fff2de/$W/g" -e 's/#ffd24a/#ff9be8/g' -e 's/#d2483f/#ff2b6e/g' -e "s/#3d88a8/$CY/g" -e 's/#5b8a4a/#7df9ff/g' -e 's/#7f5fc4/#a44bff/g' \
		-e 's/#8a5a3c/#3b2a6b/g' -e 's/#8a6f96/#2b2350/g' -e "s/#e0567a/$MG/g" -e "s/#f29ab8/$MG/g" -e 's/#5a3826/#22163f/g' -e "s/#e8b98a/$CY/g" -e "s/#e8a0b0/$MG/g" -e 's/#2f2440/#161030/g' "$f" > $N/cosmetics/$(basename $f)
done
