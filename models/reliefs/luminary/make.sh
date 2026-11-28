#!/bin/zsh
set -euo pipefail

NAME="luminary"
IMAGE_VERSION=120
CONFIG_VERSION="03"
CONFIG_COMMENT="for blue glass reflective image"

INTERMEDIATE_DIR="intermediates"
OUT_DIR="out"

mkdir -p "$INTERMEDIATE_DIR" "$OUT_DIR"

# left and right images are 1000x1000
# front, top, and back are 1527x1000
IMAGE_HEIGHT=1000           # pixels
BLUR_RADIUS=1.2             # pixels


# RISE and FRAME_ABOVE_RELIEF
# are the two key parameters for image tone.
# F_A_R is minimum thickness of the final porcelain,
# and RISE is the maximum variation of final porcelain thickness.

# Thickness of the base of the relief print.
# Doesn't affect relief.
# You might want this thicker than seemingly necessary
# to increase the space for the clay slicer to pass over.
BASE=4.0                    # mm

# maximum variation in relief altitude.
RISE=1.5                    # mm

# minimum thickness of the porcelain.
FRAME_ABOVE_RELIEF=3.0      # mm

# specific for this project
SIZE_SQUARE=75              # mm
SIZE_WIDE=115               # mm


# width of the frame wall
FRAME_LATERAL_THICKNESS=2.5 # mm

# lateral margin between relief and wall
FRAME_LATERAL_PADDING=4     # mm

# Height of lowest points in the relief
# above the lateral padding.
# Zero for transmission prints.
PADDING_EXTRA_HEIGHT=4.0    # mm


# these can be anything
STL_FRAME_WIDE="${INTERMEDIATE_DIR}/frame_wide.stl"
STL_FRAME_SQUARE="${INTERMEDIATE_DIR}/frame_square.stl"

IMAGES=()
SIZES=()
FRAMES=()

IMAGES+=("src_frnt")
SIZES+=($SIZE_WIDE)
FRAMES+=($STL_FRAME_WIDE)

# IMAGES+=("src_left")
# SIZES+=($SIZE_SQUARE)
# FRAMES+=($STL_FRAME_SQUARE)

# IMAGES+=("src_rght")
# SIZES+=($SIZE_SQUARE)
# FRAMES+=($STL_FRAME_SQUARE)

# IMAGES+=("src_back")
# SIZES+=($SIZE_WIDE)
# FRAMES+=($STL_FRAME_WIDE)

# IMAGES+=("src_top3")
# SIZES+=($SIZE_WIDE)
# FRAMES+=($STL_FRAME_WIDE)


make_frame() {
    local _FRAME_ABOVE_RELIEF="$1"
    local _FRAME_LATERAL_THICKNESS="$2"
    local _FRAME_LATERAL_PADDING="$3"
    local FRAME_WIDTH="$4"
    local FRAME_DEPTH="$5"
    local FRAME_RELIEF_PEAK="$6"
    local FRAME_BASE_Z="$7"
    local STL_FRAME="$8"
    local _FRAME_ABOVE_RELIEF_EXTRA="$9"


    # derived parameters
    local FRAME_LATERAL_TOTALPAD=$(( (_FRAME_LATERAL_PADDING + _FRAME_LATERAL_THICKNESS) * 2 ))
    local FRAME_OUTER_HEIGHT=$((FRAME_RELIEF_PEAK + _FRAME_ABOVE_RELIEF + _FRAME_ABOVE_RELIEF_EXTRA))
    local FRAME_OUTER_WIDTH=$((FRAME_WIDTH + FRAME_LATERAL_TOTALPAD))
    local FRAME_OUTER_DEPTH=$((FRAME_DEPTH + FRAME_LATERAL_TOTALPAD))
    local FRAME_CAVITY_HEIGHT=$FRAME_OUTER_HEIGHT
    local FRAME_CAVITY_WIDTH=$((FRAME_OUTER_WIDTH - _FRAME_LATERAL_THICKNESS * 2))
    local FRAME_CAVITY_DEPTH=$((FRAME_OUTER_DEPTH - _FRAME_LATERAL_THICKNESS * 2))
    local FRAME_CAVITY_OFFSET_Z=$FRAME_BASE_Z
    local FRAME_OUTER_OFFSET_Z=$((FRAME_OUTER_HEIGHT / 2))

    # temporary STL files
    local STL_BASENAME="${STL_FRAME:t:r}"
    local STL_PREFIX="${INTERMEDIATE_DIR}/_${STL_BASENAME}"
    local STL_CUBE="${STL_PREFIX}_cube.stl"
    local STL_FRAME_OUTER="${STL_PREFIX}_outer.stl"
    local STL_FRAME_CAVITY="${STL_PREFIX}_cavity.stl"
    local STL_FRAME_1="${STL_PREFIX}_1.stl"

    stl_cube -w 1 "${STL_CUBE}"

    stl_transform                  \
        -sx $FRAME_OUTER_WIDTH     \
        -sy $FRAME_OUTER_DEPTH     \
        -sz $FRAME_OUTER_HEIGHT    \
        "${STL_CUBE}" "${STL_FRAME_OUTER}"

    stl_transform                  \
        -sx $FRAME_CAVITY_WIDTH    \
        -sy $FRAME_CAVITY_DEPTH    \
        -sz $FRAME_CAVITY_HEIGHT   \
        -tz $FRAME_CAVITY_OFFSET_Z \
        "${STL_CUBE}" "${STL_FRAME_CAVITY}"

    stl_boolean \
        -a "${STL_FRAME_OUTER}" \
        -b "${STL_FRAME_CAVITY}" \
        -d "${STL_FRAME_1}"

    stl_transform                 \
        -tz $FRAME_OUTER_OFFSET_Z \
        "${STL_FRAME_1}" "${STL_FRAME}"
}


# frame generation. All values in mm.
make_frame                   \
    $FRAME_ABOVE_RELIEF      \
    $FRAME_LATERAL_THICKNESS \
    $FRAME_LATERAL_PADDING   \
    $SIZE_WIDE               \
    $SIZE_SQUARE             \
    $((BASE + RISE))         \
    $BASE                    \
    "$STL_FRAME_WIDE"        \
    $PADDING_EXTRA_HEIGHT

make_frame                   \
    $FRAME_ABOVE_RELIEF      \
    $FRAME_LATERAL_THICKNESS \
    $FRAME_LATERAL_PADDING   \
    $SIZE_SQUARE             \
    $SIZE_SQUARE             \
    $((BASE + RISE))         \
    $BASE                    \
    "$STL_FRAME_SQUARE"      \
    $PADDING_EXTRA_HEIGHT


VERSION="${IMAGE_VERSION}_${CONFIG_VERSION}"
COUNT=${#IMAGES[@]}

run_stage() {
    local stage="$1"
    local n image size frame bas pxd png rlf out

    echo "Stage '${stage}'.."

    for (( n=1; n<=COUNT; n++ )); do
        image="${IMAGES[n]}"
        size="${SIZES[n]}"
        frame="${FRAMES[n]}"

        bas="${NAME}_${VERSION}_${image}"
        pxd="${image}_${IMAGE_VERSION}.pxd"
        png="${INTERMEDIATE_DIR}/${bas}.png"
        rlf="${INTERMEDIATE_DIR}/${bas}_rlf.stl"
        out="${OUT_DIR}/${bas}.stl"

        case "$stage" in
            export)
                echo "Exporting ${pxd} -> ${png} .."
                ./pxd2png "$pxd" "$png" "$IMAGE_HEIGHT" "$BLUR_RADIUS"
                ;;

            relief)
                local FINAL_BASE=$((BASE + PADDING_EXTRA_HEIGHT))
                echo "Relief ${png} -> ${rlf} .."
                relief "$png" "$rlf"       \
                    --valley "$FINAL_BASE" \
                    --rise "$RISE"         \
                    --size "$size"         \
                    --invert               \
                    --flip                 \

                ;;

            merge)
                echo "Framing ${rlf} -> ${out} .."
                stl_merge -o "$out" "$rlf" "$frame"
                ;;
        esac
    done
}


STAGE="${1:-export}"

case "$STAGE" in
    export)
        run_stage export
        run_stage relief
        run_stage merge
        ;;

    relief)
        run_stage relief
        run_stage merge
        ;;

    merge)
        run_stage merge
        ;;

    *)
        echo "Usage: $0 [export|relief|merge]" >&2
        exit 1
        ;;
esac


for image in "${IMAGES[@]}"; do
    local bas="${NAME}_${VERSION}_${image}"
    echo "open \"${OUT_DIR}/${bas}.stl\""
done