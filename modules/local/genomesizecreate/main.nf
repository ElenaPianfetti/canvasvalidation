


process GENOMESIZECREATE {
    tag "$meta.id"
    label 'process_single'


    container 'localhost:5000/create-genome-size-nextflow:5.2.10.49'

    input:
    tuple val(meta), path(fasta, stageAs: 'reference/genome.fa')

    output:

    tuple val(meta), path("GenomeSize.xml"), emit: xml


    path "versions.yml"                    , emit: versions

    when:
    task.ext.when == null || task.ext.when

    script:
"""
    CreateGenomeSizeFile \\
        -s "Homo sapiens (NCBI ${meta.assembly})" \\
        -g reference \\
        -out .

    test -s GenomeSize.xml

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        CreateGenomeSizeFile: \$(CreateGenomeSizeFile --version | awk '/^CreateGenomeSizeFile / {print \$2}')
    END_VERSIONS
    """

    stub:

    """
    touch GenomeSize.xml

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        CreateGenomeSizeFile: \$(CreateGenomeSizeFile --version | awk '/^CreateGenomeSizeFile / {print \$2}')
    END_VERSIONS
    """
}
