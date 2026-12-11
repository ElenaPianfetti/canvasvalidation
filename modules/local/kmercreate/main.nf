process KMERCREATE {
    tag "$meta.id"
    label 'process_high_memory'

    container 'quay.io/nf-core/canvas:1.40.0'

    input:
    tuple val(meta), path(fasta, stageAs: 'genome.fa'), val(mode)

    output:
    tuple val(meta), val(mode), path("kmer.fa"), emit: kmer
    tuple val(meta), val(mode), path("run.log"), emit: log
    tuple val(meta), val(mode), path("run_sanitized.log"), emit: sanitized_log

    path "versions.yml", emit: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    if (mode != 'modern') {
        error "Unsupported K-mer generation mode: ${mode}"
    }

    """
    test -s genome.fa

    bash /opt/canvas/Tools/FlagUniqueKmers/FlagUniqueKmers genome.fa kmer.fa > run.log 2>&1 || {
        cat run.log >&2
        exit 1
    }

    test -s kmer.fa

    sed -E 's@^[0-9]{2}/[0-9]{2}/[0-9]{4} [0-9]{2}:[0-9]{2}:[0-9]{2} @@' \\
        run.log > run_sanitized.log

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        canvas: 1.40.0.1613
    END_VERSIONS
    """

    stub:
    if (mode != 'modern') {
        error "Unsupported K-mer generation mode: ${mode}"
    }

    """
    touch kmer.fa
    touch run.log
    touch run_sanitized.log

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        canvas: 1.40.0.1613
    END_VERSIONS
    """
}
