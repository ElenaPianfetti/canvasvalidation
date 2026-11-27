# Reference comparison functions (sourced by 01a_check_reference.sh).

canonical_name() {
    local name="$1" bare
    if (( NORMALIZE_NAMES )); then
        bare="${name#chr}"
        case "${bare}" in
            [1-9]|1[0-9]|2[0-2]|X|Y) name="${bare}" ;;
            M|MT) name=MT ;;
        esac
    fi
    printf '%s\n' "${name}"
}

load_contig_maps() {
    declare -gA BASE_NAMES=() REF_NAMES=() BASE_LENGTHS=() REF_LENGTHS=()
    declare -ga BASE_ORDER=() REF_ORDER=()
    local side file name length key
    for side in BASE REF; do
        if [[ "${side}" == BASE ]]; then
            file="${ILLUMINA_REF}.fai"
        else
            file="${REF}.fai"
        fi
        local -n names="${side}_NAMES" lengths="${side}_LENGTHS" order="${side}_ORDER"
        while IFS=$'\t' read -r name length _; do
            [[ -n "${name}" && "${length}" =~ ^[0-9]+$ ]] || return 2
            key=$(canonical_name "${name}") || return 2
            if [[ ${names[${key}]+exists} ]]; then
                echo "ERROR: Duplicate contig key ${key} in ${file}" >&2
                return 2
            fi
            names["${key}"]="${name}"
            lengths["${key}"]="${length}"
            order+=("${key}")
        done < "${file}"
        (( ${#order[@]} > 0 )) || return 2
        unset -n names lengths order
    done
}

extract_md5() {
    awk -F '\t' '
        /^@SQ/ {
            sn=""; md5=""
            for (i=1; i<=NF; i++) {
                if ($i ~ /^SN:/) sn=substr($i,4)
                if ($i ~ /^M5:/) md5=substr($i,4)
            }
            print sn "\t" md5
        }
    ' "$1"
}

sequence_md5() {
    local fasta="$1"
    local chr="$2"
    local mode="$3"

    case "${mode}" in
        uppercase)
            samtools faidx "${fasta}" "${chr}" | sed '1d' | tr -d '\n\r' | tr '[:lower:]' '[:upper:]' | md5sum | awk '{print $1}'
            ;;
        normalized)
            samtools faidx "${fasta}" "${chr}" | sed '1d' | tr -d '\n\r' | tr '[:lower:]' '[:upper:]' | sed 's/[^ACGT]/N/g' | md5sum | awk '{print $1}'
            ;;
        *)
            echo "ERROR: Unknown normalization mode: ${mode}" >&2
            return 2
            ;;
    esac
}

check_fai() {
    echo "=== FASTA index comparison ==="
    local key shared=0 illumina_only=0 ref_only=0 length_mismatch=0 order_match=Yes
    local -a base_shared=() ref_shared=()
    for key in "${BASE_ORDER[@]}"; do
        if [[ ${REF_NAMES[${key}]+exists} ]]; then
            (( shared += 1 ))
            base_shared+=("${key}")
            if [[ "${BASE_LENGTHS[${key}]}" != "${REF_LENGTHS[${key}]}" ]]; then
                (( length_mismatch += 1 ))
            fi
        else
            (( illumina_only += 1 ))
        fi
    done
    for key in "${REF_ORDER[@]}"; do
        if [[ ${BASE_NAMES[${key}]+exists} ]]; then
            ref_shared+=("${key}")
        else
            (( ref_only += 1 ))
        fi
    done
    if [[ "$(printf '%s\n' "${base_shared[@]}")" != "$(printf '%s\n' "${ref_shared[@]}")" ]]; then
        order_match=No
    fi
    printf '%-32s %8s\n' \
        'Illumina contigs:' "${#BASE_ORDER[@]}" \
        'Reference contigs:' "${#REF_ORDER[@]}" \
        'Shared contigs:' "${shared}" \
        'Illumina-only contigs:' "${illumina_only}" \
        'Reference-only contigs:' "${ref_only}" \
        'Contigs with different lengths:' "${length_mismatch}" \
        'Shared contig order matches:' "${order_match}"
    echo
    if (( illumina_only == 0 && ref_only == 0 && length_mismatch == 0 )) && [[ "${order_match}" == Yes ]]; then
        echo "MATCH: Contig names, lengths and order"
    else
        echo "DIFFERENT: Contig structure"
        return 1
    fi
}

normalized_dictionary() {
    local name checksum entries
    entries=$(extract_md5 "$1") || return 2
    if [[ -z "${entries}" ]]; then
        echo "ERROR: No sequence entries in $1" >&2
        return 2
    fi
    while IFS=$'\t' read -r name checksum; do
        if [[ -z "${name}" || ! "${checksum}" =~ ^[[:xdigit:]]{32}$ ]]; then
            echo "ERROR: Invalid dictionary entry in $1: ${name}" >&2
            return 2
        fi
        printf '%s\t%s\n' "$(canonical_name "${name}")" "${checksum}"
    done <<< "${entries}"
}

check_dict() {
    echo "=== Sequence dictionary MD5 comparison ==="

    local ref_dict illumina_dict
    ref_dict="$(dirname "${REF}")/genome.dict"
    illumina_dict="$(dirname "${ILLUMINA_REF}")/genome.dict"

    for dict in "${ref_dict}" "${illumina_dict}"; do
        [[ -f "${dict}" ]] || {
            echo "ERROR: Missing dictionary: ${dict}" >&2
            return 2
        }
    done

    local a b
    a=$(normalized_dictionary "${illumina_dict}") || return 2
    b=$(normalized_dictionary "${ref_dict}") || return 2

    if [[ "${a}" == "${b}" ]]; then
        echo "MATCH: Sequence dictionary MD5 checksums"
    else
        echo "DIFFERENT: Sequence dictionary MD5 checksums"
        return 1
    fi
}

check_normalized() {
    echo "=== IUPAC-normalized comparison ==="
    local chr a b
    local compared=0 different=0 missing=0
    for chr in "${BASE_ORDER[@]}"; do
        if [[ ! ${REF_NAMES[${chr}]+exists} ]]; then
            (( missing += 1 ))
            continue
        fi
        a=$(sequence_md5 "${ILLUMINA_REF}" "${BASE_NAMES[${chr}]}" normalized) || return 2
        b=$(sequence_md5 "${REF}" "${REF_NAMES[${chr}]}" normalized) || return 2
        (( compared += 1 ))
        if [[ "${a}" == "${b}" ]]; then
            printf 'MATCH\t%s\n' "${chr}"
        else
            printf 'DIFFERENT\t%s\t%s\t%s\n' "${chr}" "${a}" "${b}"
            (( different += 1 ))
        fi
    done
    echo
    echo "Contigs compared: ${compared}"
    echo "Contigs differing: ${different}"
    echo "Illumina-only contigs: ${missing}"
    if (( different == 0 && missing == 0 && compared > 0 )); then
        echo "MATCH: All Illumina contigs after normalization"
    else
        return 1
    fi
}

chromosome_one() {
    local -n names="$1"
    if [[ ${names[chr1]+exists} ]]; then
        printf '%s\n' "${names[chr1]}"
    elif [[ ${names[1]+exists} ]]; then
        printf '%s\n' "${names[1]}"
    else
        echo "ERROR: Chromosome 1 not found" >&2
        return 2
    fi
}

check_chr1() {
    echo "=== Uppercase chr1 comparison ==="

    local a b base_chr ref_chr
    base_chr=$(chromosome_one BASE_NAMES) || return 2
    ref_chr=$(chromosome_one REF_NAMES) || return 2
    a=$(sequence_md5 "${ILLUMINA_REF}" "${base_chr}" uppercase) || return 2
    b=$(sequence_md5 "${REF}" "${ref_chr}" uppercase) || return 2

    echo "Illumina: ${a}"
    echo "Reference: ${b}"

    if [[ "${a}" == "${b}" ]]; then
        echo "MATCH: Uppercase chr1"
    else
        echo "DIFFERENT: Uppercase chr1"
        return 1
    fi
}

check_knownbases() {
    echo "=== chr1 known-base count ==="

    local a b base_chr ref_chr
    base_chr=$(chromosome_one BASE_NAMES) || return 2
    ref_chr=$(chromosome_one REF_NAMES) || return 2
    a=$(count_known_bases "${ILLUMINA_REF}" "${base_chr}") || return 2
    b=$(count_known_bases "${REF}" "${ref_chr}") || return 2

    echo "Illumina: ${a}"
    echo "Reference: ${b}"

    if [[ "${a}" == "${b}" ]]; then
        echo "MATCH: chr1 known-base count"
    else
        echo "DIFFERENT: chr1 known-base count"
        return 1
    fi
}

count_known_bases() {
    samtools faidx "$1" "$2" | sed '1d' | tr -d '\n\r' | tr '[:lower:]' '[:upper:]' | tr -cd 'ACGT' | wc -c
}

check_shared() {
    echo "=== Shared-contig IUPAC-normalized comparison ==="

    local chr len a b
    local shared=0
    local compared=0
    local different=0
    local length_mismatch=0
    local illumina_only=0
    local ref_only=0

    for chr in "${BASE_ORDER[@]}"; do
        len="${BASE_LENGTHS[${chr}]}"
        if [[ ! ${REF_NAMES[${chr}]+exists} ]]; then
            (( illumina_only += 1 ))
            continue
        fi
        (( shared += 1 ))
        if [[ "${len}" != "${REF_LENGTHS[${chr}]}" ]]; then
            printf 'LENGTH_DIFFERENT\t%s\t%s\t%s\n' "${chr}" "${len}" "${REF_LENGTHS[${chr}]}"
            (( length_mismatch += 1 ))
            continue
        fi
        a=$(sequence_md5 "${ILLUMINA_REF}" "${BASE_NAMES[${chr}]}" normalized) || return 2
        b=$(sequence_md5 "${REF}" "${REF_NAMES[${chr}]}" normalized) || return 2
        (( compared += 1 ))
        if [[ "${a}" == "${b}" ]]; then
            printf 'MATCH\t%s\n' "${chr}"
        else
            printf 'DIFFERENT\t%s\t%s\t%s\n' "${chr}" "${a}" "${b}"
            (( different += 1 ))
        fi
    done
    for chr in "${REF_ORDER[@]}"; do
        if [[ ! ${BASE_NAMES[${chr}]+exists} ]]; then
            (( ref_only += 1 ))
        fi
    done

    echo
    echo "Shared contigs: ${shared}"
    echo "Illumina-only contigs: ${illumina_only}"
    echo "Reference-only contigs: ${ref_only}"
    echo "Contigs with different lengths: ${length_mismatch}"
    echo "Contigs compared: ${compared}"
    echo "Matching contigs: $((compared - different))"
    echo "Contigs differing: ${different}"

    if (( different > 0 || length_mismatch > 0 || compared == 0 )); then
        echo "DIFFERENT: Shared-contig comparison"
        return 1
    fi

    echo "MATCH: All shared contigs after normalization"
}
