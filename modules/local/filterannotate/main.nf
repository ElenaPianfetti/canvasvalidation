


process FILTERANNOTATE {
    tag "$meta.id"
    label 'process_single'


    conda "${moduleDir}/environment.yml"
    container "${ workflow.containerEngine in ['singularity', 'apptainer'] && !task.ext.singularity_pull_docker_container ?
        'oras://community.wave.seqera.io/library/python:3.12.16--64dc48bb3d8aadc1' :
        'community.wave.seqera.io/library/python:3.12.16--c63e48ffd171dfa7' }"

    input:
    tuple val(meta), path(filter, stageAs: 'filter.bed'), path(annotation, stageAs: 'annotation.tsv'), val(format)

    output:

    tuple val(meta), val(format), path("*.filter_annotation_mqc.json")     , emit: comparison
    tuple val(meta), val(format), path("*.filter_annotation.txt")          , emit: report
    tuple val(meta), val(format), path("*.filter_annotation_intervals.tsv"), emit: intervals
    tuple val(meta), val(format), path("*.filter_annotation_summary.tsv")  , emit: summary

    // TODO nf-core: Update the command here to obtain the version number of the software used in this module
    // TODO nf-core: If multiple software packages are used in this module, all MUST be added here
    //               by copying the line below and replacing the current tool with the extra tool(s)
    path "versions.yml"                                                   , emit: versions

    when:
    task.ext.when == null || task.ext.when

    script:
    prefix = task.ext.prefix ?: "${meta.id}_${format}"
    categories_json = groovy.json.JsonOutput.toJson(task.ext.categories ?: [])
template 'filterannotate.py'

    stub:
    prefix = task.ext.prefix ?: "${meta.id}_${format}"
    // TODO nf-core: A stub section should mimic the execution of the original module as best as possible
    //               Have a look at the following examples:
    //               Simple example: https://github.com/nf-core/modules/blob/624977dfaf562211e68a8a868ca80acc8461f1ac/modules/nf-core/cutadapt/main.nf#L34-L46
    //               Complex example: https://github.com/nf-core/modules/blob/88d43dad73a675e66bff49ebb57fe657a5909018/modules/nf-core/bedtools/split/main.nf#L32-L43
    // TODO nf-core: If the module doesn't use arguments ($args), you SHOULD remove:
    //               - The definition of args `def args = task.ext.args ?: ''` above.
    //               - The use of the variable in the script `echo $args ` below.
    """
    touch ${prefix}.filter_annotation_mqc.json
    touch ${prefix}.filter_annotation.txt
    touch ${prefix}.filter_annotation_intervals.tsv
    touch ${prefix}.filter_annotation_summary.tsv

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        python: \$(python --version | sed 's/Python //')
    END_VERSIONS
    """
}
