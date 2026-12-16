#!/usr/bin/env bash
# 用法：bash publish.sh https://github.com/<用户名>/image-to-pdf-maker.git
set -e
REPO_URL="${1:?用法: bash publish.sh https://github.com/<用户名>/<仓库名>.git}"

cd "$(dirname "$0")"

git add -A
if ! git diff --cached --quiet; then
  git commit -m "feat: 图片转PDF 1.0.0（基于 PaperWise 改造）"
fi

git branch -M main
if git remote get-url origin >/dev/null 2>&1; then
  git remote set-url origin "$REPO_URL"
else
  git remote add origin "$REPO_URL"
fi

echo "即将推送到 $REPO_URL 的 main 分支（如弹出登录窗口请按提示完成 GitHub 登录）..."
git push -u origin main

echo "推送完成。请打开仓库的 Actions 页面查看 Build Android APK，构建完成后到 Releases 下载 APK。"
