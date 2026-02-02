# 自动创建 Singularity 容器脚本

## 功能说明

这个项目包含自动为所有 LDAP 用户创建 Singularity 容器脚本的自动化工具。

## 文件说明

- `auto_create_container_scripts.sh` - 主脚本，扫描所有用户并创建容器脚本
- `auto_create_container_scripts` - Cron 定时任务配置（每 10 分钟运行一次）

## 安装步骤

1. 复制脚本到系统目录：
   ```bash
   cp auto_create_container_scripts.sh /usr/local/bin/
   chmod +x /usr/local/bin/auto_create_container_scripts.sh
   ```

2. 设置 Cron 任务：
   ```bash
   cp auto_create_container_scripts /etc/cron.d/
   chmod 644 /etc/cron.d/auto_create_container_scripts
   ```

3. 创建日志文件：
   ```bash
   touch /var/log/auto_create_container_scripts.log
   chmod 644 /var/log/auto_create_container_scripts.log
   ```

## 工作原理

1. 脚本每 10 分钟自动扫描 `/home` 目录下的所有用户
2. 检查每个 LDAP 用户（UID > 10000）是否有容器脚本
3. 如果缺失，自动创建 `/home/$USER/ood-container-shell.sh`
4. 容器脚本使用 `/root/llamafactory.sif` 镜像
5. 自动挂载用户主目录、SLURM 和 munge 相关文件

## 日志

日志文件位置：`/var/log/auto_create_container_scripts.log`

## 手动运行

```bash
/usr/local/bin/auto_create_container_scripts.sh
```

## 相关文件

- 用户登录时自动创建脚本（PAM）: `/etc/pam.d/mk_user_dir.sh`
- nginx_stage wrapper: `/opt/ood/nginx_stage/sbin/nginx_stage`
