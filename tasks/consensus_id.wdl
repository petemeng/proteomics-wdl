version 1.0

## 多引擎结果合并 (可选, 双引擎时启用)

task ConsensusID {
    input {
        File msfragger_psms
        File comet_psms
        String docker_image
    }

    command <<<
        python3 <<'PYEOF'
import csv
import sys

def parse_percolator_psms(filepath):
    """解析 Percolator 输出的 PSM 结果"""
    psms = {}
    with open(filepath, 'r') as f:
        reader = csv.DictReader(f, delimiter='\t')
        for row in reader:
            psm_id = row.get('PSMId', '')
            peptide = row.get('peptide', '')
            # 清理肽段格式 -.PEPTIDE.- -> PEPTIDE
            peptide_clean = peptide.strip('-.').strip('.')
            score = float(row.get('score', 0))
            qvalue = float(row.get('q-value', 1))
            posterior = float(row.get('posterior_error_prob', 1))
            proteins = row.get('proteinIds', '')

            key = peptide_clean
            if key not in psms or score > psms[key]['score']:
                psms[key] = {
                    'PSMId': psm_id,
                    'peptide': peptide_clean,
                    'score': score,
                    'q-value': qvalue,
                    'posterior_error_prob': posterior,
                    'proteinIds': proteins,
                    'source': 'engine'
                }
    return psms

print("Loading MSFragger results...")
msfragger = parse_percolator_psms("~{msfragger_psms}")
print(f"MSFragger PSMs: {len(msfragger)}")

print("Loading Comet results...")
comet = parse_percolator_psms("~{comet_psms}")
print(f"Comet PSMs: {len(comet)}")

# 合并策略: 取并集, 对于两个引擎都鉴定到的肽段取最优分数
consensus = {}

for pep, data in msfragger.items():
    data['engines'] = 'MSFragger'
    consensus[pep] = data

for pep, data in comet.items():
    if pep in consensus:
        consensus[pep]['engines'] += ';Comet'
        # 取更好的 q-value
        if data['q-value'] < consensus[pep]['q-value']:
            old_engines = consensus[pep]['engines']
            consensus[pep] = data
            consensus[pep]['engines'] = old_engines
    else:
        data['engines'] = 'Comet'
        consensus[pep] = data

# 统计
both = sum(1 for v in consensus.values() if ';' in v['engines'])
msf_only = sum(1 for v in consensus.values() if v['engines'] == 'MSFragger')
com_only = sum(1 for v in consensus.values() if v['engines'] == 'Comet')

print(f"Consensus: {len(consensus)} peptides")
print(f"  Both engines: {both}")
print(f"  MSFragger only: {msf_only}")
print(f"  Comet only: {com_only}")

# 输出合并结果
with open("consensus_psms.tsv", 'w', newline='') as f:
    writer = csv.writer(f, delimiter='\t')
    writer.writerow(['PSMId', 'peptide', 'score', 'q-value',
                     'posterior_error_prob', 'proteinIds', 'engines'])
    for pep, data in sorted(consensus.items(), key=lambda x: x[1]['q-value']):
        writer.writerow([
            data['PSMId'], data['peptide'], data['score'],
            data['q-value'], data['posterior_error_prob'],
            data['proteinIds'], data['engines']
        ])

print("Consensus output written.")
PYEOF
    >>>

    output {
        File consensus_psms = "consensus_psms.tsv"
    }

    runtime {
        docker: docker_image
        memory: "4G"
        cpu: 2
        disks: "local-disk 20 HDD"
    }
}
