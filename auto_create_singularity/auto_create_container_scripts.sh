#!/bin/bash
#
# 自动扫描并创建容器脚本
# 检查所有 LDAP 用户，如果缺少容器脚本则自动创建
#

CONTAINER_IMAGE="/root/llamafactory.sif"
SINGULARITY_PATH="/opt/ohpc/pub/libs/singularity/3.7.1/bin/singularity"
LOG_FILE="/var/log/auto_create_container_scripts.log"

# 日志函数
log_message() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

# 检查容器镜像是否存在
if [ ! -f "$CONTAINER_IMAGE" ]; then
    log_message "错误: 容器镜像不存在: $CONTAINER_IMAGE"
    exit 1
fi

# 检查 Singularity 是否存在
if [ ! -f "$SINGULARITY_PATH" ]; then
    log_message "错误: Singularity 不存在: $SINGULARITY_PATH"
    exit 1
fi

log_message "=== 开始扫描用户并创建容器脚本 ==="

created_count=0
skipped_count=0
error_count=0

# 扫描所有 /home 下的用户目录
for user_home in /home/*; do
    # 跳过非目录
    if [ ! -d "$user_home" ]; then
        continue
    fi
    
    username=$(basename "$user_home")
    
    # 跳过系统用户
    if [ "$username" == "root" ] || [ "$username" == "nfsnobody" ]; then
        continue
    fi
    
    # 获取用户 UID
    user_uid=$(id -u "$username" 2>/dev/null)
    if [ -z "$user_uid" ]; then
        log_message "跳过 $username (无法获取 UID)"
        continue
    fi
    
    # 只处理 LDAP 用户（UID > 10000，排除 nfsnobody 65534）
    if [ "$user_uid" -le 10000 ] || [ "$user_uid" -eq 65534 ]; then
        continue
    fi
    
    container_script="$user_home/ood-container-shell.sh"
    
    # 如果脚本已存在，跳过
    if [ -f "$container_script" ]; then
        skipped_count=$((skipped_count + 1))
        continue
    fi
    
    # 获取用户 GID
    user_gid=$(id -g "$username" 2>/dev/null)
    if [ -z "$user_gid" ]; then
        log_message "错误: 无法获取 $username 的 GID"
        error_count=$((error_count + 1))
        continue
    fi
    
    # 创建容器脚本
    cat > "$container_script" << CONTAINER_SCRIPT_EOF
#!/bin/bash

# 設定環境變數
export PATH="/opt/ohpc/pub/modulefiles:\$PATH"
export MODULEPATH="/opt/ohpc/pub/modulefiles"

# 載入 singularity module
if command -v module >/dev/null 2>&1; then
    module load singularity
fi

# 如果還是找不到 singularity，使用完整路徑
if ! command -v singularity >/dev/null 2>&1; then
    SINGULARITY_CMD="$SINGULARITY_PATH"
else
    SINGULARITY_CMD="singularity"
fi

# 啟動 container，掛載 SLURM 和 munge 相關檔案
\$SINGULARITY_CMD exec --no-home --containall \\
  --bind "$user_home:$user_home" \\
  --bind "/tmp:/tmp" \\
  --bind "/usr/bin/sbatch:/usr/bin/sbatch" \\
  --bind "/usr/bin/squeue:/usr/bin/squeue" \\
  --bind "/usr/bin/scontrol:/usr/bin/scontrol" \\
  --bind "/usr/bin/scancel:/usr/bin/scancel" \\
  --bind "/usr/bin/sinfo:/usr/bin/sinfo" \\
  --bind "/etc/slurm:/etc/slurm" \\
  --bind "/etc/passwd:/etc/passwd" \\
  --bind "/etc/group:/etc/group" \\
  --bind "/usr/lib64/libslurm.so.40.0.0:/usr/lib64/libslurm.so.40.0.0" \\
  --bind "/usr/lib64/slurm/libslurmfull.so:/usr/lib64/slurm/libslurmfull.so" \\
  --bind "/usr/lib64/libmunge.so:/usr/lib64/libmunge.so" \\
  --bind "/usr/lib64/libmunge.so.2:/usr/lib64/libmunge.so.2" \\
  --bind "/usr/lib64/libmunge.so.2.0.0:/usr/lib64/libmunge.so.2.0.0" \\
  --bind "/usr/lib64/slurm/auth_munge.so:/usr/lib64/slurm/auth_munge.so" \\
  --bind "/usr/lib64/slurm/cred_munge.so:/usr/lib64/slurm/cred_munge.so" \\
  --bind "/usr/lib64/slurm/hash_k12.so:/usr/lib64/slurm/hash_k12.so" \\
  --bind "/usr/lib64/slurm/accounting_storage_slurmdbd.so:/usr/lib64/slurm/accounting_storage_slurmdbd.so" \\
  --bind "/var/run/munge:/var/run/munge" \\
  --pwd "$user_home" \\
  "$CONTAINER_IMAGE" /bin/bash -l
CONTAINER_SCRIPT_EOF
    
    chmod +x "$container_script"
    chown "$user_uid:$user_gid" "$container_script"
    
    log_message "✓ 已创建容器脚本: $username (UID: $user_uid)"
    created_count=$((created_count + 1))
done

log_message "=== 扫描完成 ==="
log_message "创建: $created_count 个脚本"
log_message "跳过: $skipped_count 个用户（脚本已存在）"
log_message "错误: $error_count 个用户"
log_message ""

