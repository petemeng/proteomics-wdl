version 1.0

## 数据库预处理: 合并 FASTA + 污染蛋白库, 生成 target-decoy

task PrepareDatabase {
    input {
        File fasta_db
        File contaminant_db
        String docker_image
    }

    command <<<
        python3 <<'EOF'
import sys

def reverse_sequence(seq):
    """反转蛋白序列生成 decoy"""
    return seq[::-1]

def parse_fasta(filepath):
    """解析 FASTA 文件"""
    proteins = []
    header = None
    seq_lines = []
    with open(filepath, 'r') as f:
        for line in f:
            line = line.strip()
            if line.startswith('>'):
                if header is not None:
                    proteins.append((header, ''.join(seq_lines)))
                header = line
                seq_lines = []
            elif line:
                seq_lines.append(line)
        if header is not None:
            proteins.append((header, ''.join(seq_lines)))
    return proteins

def write_fasta(proteins, filepath, line_width=60):
    """写入 FASTA 文件"""
    with open(filepath, 'w') as f:
        for header, seq in proteins:
            f.write(header + '\n')
            for i in range(0, len(seq), line_width):
                f.write(seq[i:i+line_width] + '\n')

# 读取 target 库和污染蛋白库
target_proteins = parse_fasta("~{fasta_db}")
contaminant_proteins = parse_fasta("~{contaminant_db}")

# 为污染蛋白添加 CONTAMINANT_ 前缀
tagged_contaminants = []
for header, seq in contaminant_proteins:
    if not header.startswith('>CONTAMINANT_'):
        header = '>CONTAMINANT_' + header[1:]
    tagged_contaminants.append((header, seq))

# 合并 target + contaminant
all_target = target_proteins + tagged_contaminants

# 生成 decoy (反转序列)
decoy_proteins = []
for header, seq in all_target:
    decoy_header = '>DECOY_' + header[1:]
    decoy_seq = reverse_sequence(seq)
    decoy_proteins.append((decoy_header, decoy_seq))

# 写入合并后的 target-decoy 库
all_proteins = all_target + decoy_proteins
write_fasta(all_proteins, 'target_decoy.fasta')

# 统计信息
print(f"Target proteins: {len(target_proteins)}")
print(f"Contaminant proteins: {len(tagged_contaminants)}")
print(f"Decoy proteins: {len(decoy_proteins)}")
print(f"Total entries: {len(all_proteins)}")
EOF
    >>>

    output {
        File decoy_fasta = "target_decoy.fasta"
    }

    runtime {
        docker: docker_image
        memory: "4G"
        cpu: 2
        disks: "local-disk 50 HDD"
    }
}
