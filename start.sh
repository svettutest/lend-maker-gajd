#!/bin/bash
# Первый запуск Ленд-мейкера на Маке одной строкой из гайда (её 03.11: «надо предусматривать все варианты»):
#   bash -c "$(curl -fsSL https://lend-maker-gajd.vercel.app/start.sh)"
# Ставит GitHub CLI без Homebrew (на Intel и на macOS 13–14 Homebrew больше не выпускает готовые программы, и Claude
# застревал уже на входе в GitHub), входит в GitHub (человек подтверждает в браузере), скачивает агента в ./lend-maker
# или обновляет его там и запускает ustanovka.sh. Повторный запуск безопасен: клиенты, сайты и настройки не трогаются.
REPO="proagentsai/lend-maker"
DIR="${LEND_DIR:-$PWD/lend-maker}"
LOCAL="$HOME/.local"; mkdir -p "$LOCAL/bin"
export PATH="$LOCAL/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
TMPD=$(mktemp -d); trap 'rm -rf "$TMPD"' EXIT
skazat() { printf "\n>>> %s\n" "$1"; }
stop() { printf "\n>>> %s\n" "$1"; exit 1; }
est_git() { xcode-select -p >/dev/null 2>&1; }   # без инструментов разработчика /usr/bin/git только просит их поставить
[ "$(uname)" = Darwin ] || stop "Эта строка для Мака. На Windows агент ставится через ustanovka.ps1, как в гайде."

if ! command -v gh >/dev/null 2>&1; then
  echo "  ставлю GitHub CLI…"
  a=amd64; [ "$(uname -m)" = arm64 ] && a=arm64
  v=$(curl -fsSLI -o /dev/null -w '%{url_effective}' https://github.com/cli/cli/releases/latest); v=${v##*/v}
  curl -fsSL --retry 3 -o "$TMPD/gh.zip" "https://github.com/cli/cli/releases/download/v$v/gh_${v}_macOS_$a.zip" \
    && unzip -oq "$TMPD/gh.zip" -d "$TMPD" && install -m 755 "$TMPD"/gh_*/bin/gh "$LOCAL/bin/gh" \
    || stop "GitHub CLI не скачался. Проверьте интернет и запустите эту же строку ещё раз."
fi
if ! gh auth status >/dev/null 2>&1; then
  skazat "Вход в GitHub. Нажмите Enter, откроется браузер: вставьте код, который напечатан здесь, и подтвердите. На вопросы здесь тоже Enter."
  if est_git; then gh auth login --web -h github.com -p https; else gh auth login --web -h github.com -p ssh --skip-ssh-key; fi
  gh auth status >/dev/null 2>&1 || stop "Вход в GitHub не прошёл. Запустите эту же строку ещё раз."
fi
gh api "repos/$REPO" >/dev/null 2>&1 \
  || stop "Аккаунт GitHub $(gh api user -q .login 2>/dev/null) не видит агента. Примите приглашение из письма GitHub этим же аккаунтом (или выйдите: gh auth logout, и войдите тем, на чью почту пришло письмо), потом запустите строку ещё раз."

if [ -d "$DIR/.git" ] && est_git; then
  echo "  обновляю агента…"
  git -C "$DIR" pull --ff-only -q || echo "  через git не обновился, беру как есть"
elif [ ! -e "$DIR" ] && est_git; then
  echo "  скачиваю агента…"
  gh repo clone "$REPO" "$DIR" -- -q || stop "Агент не скачался. Запустите эту же строку ещё раз."
else
  echo "  скачиваю агента…"
  gh api "repos/$REPO/zipball" > "$TMPD/agent.zip" && unzip -q "$TMPD/agent.zip" -d "$TMPD/a" \
    || stop "Агент не скачался. Запустите эту же строку ещё раз."
  mkdir -p "$DIR" && cp -R "$(find "$TMPD/a" -mindepth 1 -maxdepth 1 -type d | head -1)/." "$DIR/"
fi
cd "$DIR" || stop "Нет папки $DIR."
echo "  агент в папке $DIR"
exec bash ustanovka.sh "$@"
