version 1.0

## PSM 重打分 - Percolator

task PSMRescoring {
    input {
        Array[File] indexed_psm_files
        String docker_image
        Int cpu
        String memory
    }

    command <<<
        # 合并所有样本的 PSM TSV 文件
        python3 <<'PYEOF'
import os
files = ["~{sep='","' indexed_psm_files}".split(",")]
# 实际用 WDL Array 展开
PYEOF

        # 合并 TSV (保留第一个文件的 header)
        head -1 ~{indexed_psm_files[0]} > merged_psms.tsv
        for f in ~{sep=' ' indexed_psm_files}; do
            tail -n +2 "$f" >> merged_psms.tsv
        done

        echo "Merged PSMs: $(wc -l < merged_psms.tsv) lines"

        # 运行 Percolator
        percolator \
            --weights percolator.weights.tsv \
            --results-psms percolator.target.psms.txt \
            --decoy-results-psms percolator.decoy.psms.txt \
            --results-peptides percolator.target.peptides.txt \
            --decoy-results-peptides percolator.decoy.peptides.txt \
            --num-threads ~{cpu} \
            --post-processing-tdc \
            merged_psms.tsv

        echo "Percolator completed"
    >>>

    output {
        File target_psms = "percolator.target.psms.txt"
        File decoy_psms = "percolator.decoy.psms.txt"
        File target_peptides = "percolator.target.peptides.txt"
        File weights = "percolator.weights.tsv"
    }

    runtime {
        docker: docker_image
        memory: memory
        cpu: cpu
        disks: "local-disk 50 HDD"
    }
}
