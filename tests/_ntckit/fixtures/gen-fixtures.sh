#!/usr/bin/env bash
# gen-fixtures.sh — deterministic, seeded generators for the NTC shared formats.
# One place to make tiny valid inputs so every repo's fixtures look the same.
# All generators are SEEDED (fixed seed => byte-identical output) to avoid flaky tests.
#
#   gen-fixtures.sh bedgraph     [--seed N] [--rows K] [--chr chr1] [--strand +|-]
#   gen-fixtures.sh formakeheatmap [--seed N] [--rows K] [--chr chr1]
#   gen-fixtures.sh gtf          [--seed N] [--rows K] [--chr chr1]
#   gen-fixtures.sh chromsizes   [--chr chr1:100000,chr2:50000]
#   gen-fixtures.sh metadata-csv [--rows K]        # PRO-seq 12-col metadata CSV header + rows
# Output goes to stdout; redirect into tests/fixtures/<name>.
set -euo pipefail
cmd="${1:-}"; shift || true
SEED=1; ROWS=10; CHR=chr1; STRAND=+
CHROMS="chr1:100000,chr2:50000"
while [ $# -gt 0 ]; do case "$1" in
  --seed) SEED="$2"; shift 2;; --rows) ROWS="$2"; shift 2;;
  --chr) CHR="$2"; shift 2;; --strand) STRAND="$2"; shift 2;;
  *) shift;; esac; done

# Park-Miller MINSTD PRNG (a=16807, m=2^31-1): deterministic on ANY awk — all
# products stay < 2^53 so IEEE-double integer math is exact. awk rand() is NOT
# portable-deterministic, so we never use it for fixtures.
PRNG='function rnd(){ _sd=(16807*_sd)%2147483647; return _sd/2147483647 } function rint(hi){ return int(rnd()*hi) }'
case "$cmd" in
  bedgraph)   # 4-col stranded bedGraph: chr start end value (0-based, start<end)
    awk -v s="$SEED" -v n="$ROWS" -v c="$CHR" "$PRNG"'BEGIN{_sd=(s<1?1:s); p=1000;
      for(i=0;i<n;i++){st=p; en=p+rint(40)+1; v=rint(100)+1;
        printf "%s\t%d\t%d\t%d\n", c, st, en, v; p=en+rint(50)+1}}' ;;
  formakeheatmap)  # ID desc chr start end strand
    awk -v s="$SEED" -v n="$ROWS" -v c="$CHR" "$PRNG"'BEGIN{_sd=(s<1?1:s); p=500;
      for(i=1;i<=n;i++){st=p; en=p+rint(2000)+100; str=(rnd()<0.5)?"+":"-";
        printf "gene%03d\tsynthetic_gene_%d\t%s\t%d\t%d\t%s\n", i, i, c, st, en, str; p=en+rint(3000)+200}}' ;;
  gtf)        # minimal 9-col GTF (exon features)
    awk -v s="$SEED" -v n="$ROWS" -v c="$CHR" "$PRNG"'BEGIN{_sd=(s<1?1:s); p=500;
      for(i=1;i<=n;i++){st=p; en=p+rint(1500)+100; str=(rnd()<0.5)?"+":"-";
        printf "%s\tntckit\texon\t%d\t%d\t.\t%s\t.\tgene_id \"g%03d\"; transcript_id \"t%03d\";\n", c, st, en, str, i, i; p=en+rint(2000)+200}}' ;;
  chromsizes) # chr<TAB>size, from --chr chr1:100000,chr2:50000
    echo "$CHROMS" | tr ',' '\n' | awk -F: '{printf "%s\t%s\n",$1,$2}' ;;
  metadata-csv)  # PRO-seq metadata CSV: header + seeded rows (subset of the 12-col schema)
    echo "library_id,fastq_r1,fastq_r2,sample,condition,ref_genome,spike_genome,outdir"
    awk -v n="$ROWS" 'BEGIN{for(i=1;i<=n;i++){c=(i%2)?"ctrl":"treat";
      printf "lib%03d,lib%03d_R1.fastq.gz,lib%03d_R2.fastq.gz,s%d,%s,hg38,dm6,/n/scratch/out\n",i,i,i,i,c}}' ;;
  *) echo "usage: gen-fixtures.sh {bedgraph|formakeheatmap|gtf|chromsizes|metadata-csv} [opts]" >&2; exit 2;;
esac
