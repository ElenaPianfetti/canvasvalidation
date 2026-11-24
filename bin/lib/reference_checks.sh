extract_md5() {
  awk -F '\t' '
  /^@SQ/ {
    sn=""; md5=""
    for (i=1; i<=NF; i++) {
      if ($i ~ /^SN:/) sn=substr($i,4)
      if ($i ~ /^M5:/) md5=substr($i,4)
    }
    print sn "\t" md5
  }' "$1"
}

sequence_md5() {
    local fasta="$1"
    local chr="$2"
    local mode="$3"

    case "$mode" in
        uppercase)
            samtools faidx "$fasta" "$chr" |
                sed '1d' |
                tr -d '\n\r' |
                tr '[:lower:]' '[:upper:]' |
                md5sum | awk '{print $1}'
            ;;
        normalized)
            samtools faidx "$fasta" "$chr" |
                sed '1d' |
                tr -d '\n\r' |
                tr '[:lower:]' '[:upper:]' |
                sed 's/[^ACGT]/N/g' |
                md5sum | awk '{print $1}'
            ;;
        *)
            echo "ERROR: Unknown normalization mode: $mode" >&2
            return 2
            ;;
    esac
}

check_fai() {
    echo "=== FASTA index comparison ==="

    local a b rc
    a=$(cut -f1,2 "${ILLUMINA_REF}.fai") || return 2
    b=$(cut -f1,2 "${REF}.fai") || return 2
    if diff -u <(printf '%s\n' "$a") <(printf '%s\n' "$b"); then
        echo "MATCH: Contig names, lengths and order"
    else
        rc=$?
        if (( rc != 1 )); then return 2; fi
        echo "DIFFERENT: Contig structure"
        return 1
    fi
}

check_dict() {
    echo "=== Sequence dictionary MD5 comparison ==="

    local ref_dict illumina_dict
    ref_dict="$(dirname "$REF")/genome.dict"
    illumina_dict="$(dirname "$ILLUMINA_REF")/genome.dict"

    for dict in "$ref_dict" "$illumina_dict"; do
        [[ -f "$dict" ]] || {
            echo "ERROR: Missing dictionary: $dict" >&2
            return 2
        }
    done

    local a b
    a=$(extract_md5 "$illumina_dict") || return 2
    b=$(extract_md5 "$ref_dict") || return 2

    if [[ "$a" == "$b" ]]; then
        echo "MATCH: Sequence dictionary MD5 checksums"
    else
        echo "DIFFERENT: Sequence dictionary MD5 checksums"
        return 1
    fi
}


check_normalized() {
    echo "=== IUPAC-normalized comparison ==="

    local chr a b
    local compared=0
    local different=0

    while IFS=$'\t' read -r chr _; do
        a=$(sequence_md5 "$ILLUMINA_REF" "$chr" normalized) || return 2
        b=$(sequence_md5 "$REF" "$chr" normalized) || return 2

        ((compared += 1))

        if [[ "$a" == "$b" ]]; then
            printf 'MATCH\t%s\n' "$chr"
        else
            printf 'DIFFERENT\t%s\t%s\t%s\n' "$chr" "$a" "$b"
            ((different += 1))
        fi
    done < "${ILLUMINA_REF}.fai"

    echo
    echo "Contigs compared: $compared"
    echo "Contigs differing: $different"

    if (( different == 0 )); then
        echo "MATCH: All Illumina contigs after normalization"
    else
        return 1
    fi
}

check_chr1() {
    echo "=== Uppercase chr1 comparison ==="

    local a b
    a=$(sequence_md5 "$ILLUMINA_REF" chr1 uppercase) || return 2
    b=$(sequence_md5 "$REF" chr1 uppercase) || return 2

    echo "Illumina: $a"
    echo "Reference: $b"

    if [[ "$a" == "$b" ]]; then
        echo "MATCH: Uppercase chr1"
    else
        echo "DIFFERENT: Uppercase chr1"
        return 1
    fi
}

check_knownbases() {
    echo "=== chr1 known-base count ==="

    local a b
    a=$(count_known_bases "$ILLUMINA_REF") || return 2
    b=$(count_known_bases "$REF") || return 2

    echo "Illumina: $a"
    echo "Reference: $b"

    if [[ "$a" == "$b" ]]; then
        echo "MATCH: chr1 known-base count"
    else
        echo "DIFFERENT: chr1 known-base count"
        return 1
    fi
}

count_known_bases() {
    samtools faidx "$1" chr1 |
        sed '1d' |
        tr -d '\n\r' |
        tr '[:lower:]' '[:upper:]' |
        tr -cd 'ACGT' |
        wc -c
}
