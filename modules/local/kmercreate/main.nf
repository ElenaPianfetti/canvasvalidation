


process KMERCREATE {
    tag "$meta.id"
    label 'process_high_memory'


    container {
        mode == 'modern'
            ? 'localhost:5000/canvas-nextflow:1.40.0.1613'
            : 'localhost:5000/canvas-nextflow:1.11.0'
    }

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
    if (!(mode in ['modern', 'legacy', 'legacy_patched'])) {
        error "Unsupported K-mer generation mode: ${mode}"
    }

    def executable = mode == 'legacy_patched' ? 'FlagUniqueKmers-patched' : 'FlagUniqueKmers'
    def version = mode == 'modern' ? '1.40.0.1613' : '1.11.0'
"""
    test -s genome.fa

    ${executable} genome.fa kmer.fa > run.log 2>&1

    test -s kmer.fa

    sed -E 's@^[0-9]{2}/[0-9]{2}/[0-9]{4} [0-9]{2}:[0-9]{2}:[0-9]{2} @@' \\
        run.log > run_sanitized.log

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        canvas: ${version}
    END_VERSIONS
    """

    stub:
    if (!(mode in ['modern', 'legacy', 'legacy_patched'])) {
        error "Unsupported K-mer generation mode: ${mode}"
    }

    def version = mode == 'modern' ? '1.40.0.1613' : '1.11.0'

    """
    touch kmer.fa
    touch run.log
    touch run_sanitized.log

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        canvas: ${version}
    END_VERSIONS
    """
}
