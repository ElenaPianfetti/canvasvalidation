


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

    // TODO nf-core: Update the command here to obtain the version number of the software used in this module
    // TODO nf-core: If multiple software packages are used in this module, all MUST be added here
    //               by copying the line below and replacing the current tool with the extra tool(s)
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
    // TODO nf-core: A stub section should mimic the execution of the original module as best as possible
    //               Have a look at the following examples:
    //               Simple example: https://github.com/nf-core/modules/blob/624977dfaf562211e68a8a868ca80acc8461f1ac/modules/nf-core/cutadapt/main.nf#L34-L46
    //               Complex example: https://github.com/nf-core/modules/blob/88d43dad73a675e66bff49ebb57fe657a5909018/modules/nf-core/bedtools/split/main.nf#L32-L43
    // TODO nf-core: If the module doesn't use arguments ($args), you SHOULD remove:
    //               - The definition of args `def args = task.ext.args ?: ''` above.
    //               - The use of the variable in the script `echo $args ` below.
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
