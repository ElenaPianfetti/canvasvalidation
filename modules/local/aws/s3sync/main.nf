


process AWS_S3SYNC {
    tag "$meta.id"
    label 'process_single'


    conda "${moduleDir}/environment.yml"
    container "${ workflow.containerEngine in ['singularity', 'apptainer'] && !task.ext.singularity_pull_docker_container
    ? 'oras://community.wave.seqera.io/library/awscli:2.43.2--d8de28537dea4de6'
    : 'community.wave.seqera.io/library/awscli:2.43.2--a9829557aee4db0a' }"

    input:
    tuple val(meta), val(url)

    output:

    tuple val(meta), path("*", type: 'dir'), emit: directory
    tuple val(meta), path("*/*"), emit: files

    path "versions.yml"           , emit: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    def args = task.ext.args ?: ''
    def prefix = task.ext.prefix ?: "${meta.id}"
"""
    mkdir -p "${prefix}"

    aws s3 sync \\
        "${url}" \\
        "${prefix}" \\
        $args

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        awscli: \$(aws --version 2>&1 | sed 's|aws-cli/||; s/ .*//')
    END_VERSIONS
    """

    stub:
    def prefix = task.ext.prefix ?: "${meta.id}"
    def stub_files = task.ext.stub_files ?: ['stub.txt']
    def touch_files = stub_files.collect { "touch \"${prefix}/${it}\"" }.join(' && ')

    """
    mkdir -p "${prefix}"
    ${touch_files}

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        awscli: \$(aws --version 2>&1 | sed 's|aws-cli/||; s/ .*//')
    END_VERSIONS
    """
}
