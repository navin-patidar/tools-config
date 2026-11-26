# Vi-style modal editing and navigation for fzf
#
# Starts in INSERT mode (type immediately to filter).
# Press Esc to enter NORMAL mode; press i/a/I/A/s/S/c/C or / to return to INSERT mode.
#
# Modes are indicated in the prompt:
#   INS >   Insert mode (typing filters the query)
#   NOR >   Normal mode (Vi navigation & query editing)
#
# Exports:
#   FZF_VI_START_ACTION  - start-event action to enter Insert mode (for tools that
#                          override --bind 'start:...', such as r_grep)
#   FZF_VI_MODE_OPTS     - fzf options string to append to FZF_DEFAULT_OPTS

() {
  # All printable keys managed by Normal mode (unbound in Insert mode, rebound in Normal mode).
  # Note: Only printable characters and `space` belong here so built-in Insert-mode keys
  # (e.g. Backspace, Tab, Enter, Ctrl-W) keep their native behavior.
  local vi_keys='a,b,c,d,e,f,g,h,i,j,k,l,m,n,o,p,q,r,s,t,u,v,w,x,y,z'
  vi_keys+=',A,B,C,D,E,F,G,H,I,J,K,L,M,N,O,P,Q,R,S,T,U,V,W,X,Y,Z'
  vi_keys+=',0,1,2,3,4,5,6,7,8,9,^,$,/,?,space'

  local copy_cmd
  if [[ -n "$WAYLAND_DISPLAY" ]] && (( $+commands[wl-copy] )); then
    copy_cmd='wl-copy'
  elif [[ -n "$DISPLAY" ]] && (( $+commands[xsel] )); then
    copy_cmd='xsel --clipboard --input'
  elif [[ -n "$DISPLAY" ]] && (( $+commands[xclip] )); then
    copy_cmd='xclip -selection clipboard'
  elif (( $+commands[wl-copy] )); then
    copy_cmd='wl-copy'
  elif (( $+commands[xsel] )); then
    copy_cmd='xsel --clipboard --input'
  elif (( $+commands[xclip] )); then
    copy_cmd='xclip -selection clipboard'
  elif (( $+commands[pbcopy] )); then
    copy_cmd='pbcopy'
  else
    copy_cmd='wl-copy'
  fi

  local header_ins='INS | Esc:normal  C-j/k:preview  C-d/u:half-page  C-f/b:page  C-n/p:down/up  Enter:select  C-c:quit'
  local header_nor='NOR | i/a/I/A//:ins  j/k/g/G:list  h/l/w/b/0/$:cursor  x/X/D/d/W/B/p:edit  y:yank  J/K/?:preview  Space:sel  q:quit'

  local to_insert="unbind(${vi_keys})+change-prompt(INS > )+change-header(${header_ins})"
  local to_normal="rebind(${vi_keys})+change-prompt(NOR > )+change-header(${header_nor})"

  export FZF_VI_START_ACTION="unbind(${vi_keys})"

  local -a opts=(
    "--prompt 'INS > '"
    "--header '${header_ins}'"
    # Start in Insert mode; Esc enters Normal mode
    "--bind 'start:${FZF_VI_START_ACTION}'"
    "--bind 'esc:${to_normal}'"

    # Always-available Vi navigation (Insert & Normal modes)
    "--bind 'ctrl-j:preview-down,ctrl-k:preview-up'"
    "--bind 'ctrl-d:half-page-down,ctrl-u:half-page-up'"
    "--bind 'ctrl-f:page-down,ctrl-b:page-up'"
    "--bind 'alt-j:preview-down,alt-k:preview-up'"
    "--bind 'alt-d:preview-half-page-down,alt-u:preview-half-page-up'"

    # Normal mode -> Insert mode transitions
    "--bind 'i:${to_insert}'"
    "--bind '/:${to_insert}'"
    "--bind 'a:forward-char+${to_insert}'"
    "--bind 'I:beginning-of-line+${to_insert}'"
    "--bind 'A:end-of-line+${to_insert}'"
    "--bind 's:delete-char+${to_insert}'"
    "--bind 'S:beginning-of-line+kill-line+${to_insert}'"
    "--bind 'c:beginning-of-line+kill-line+${to_insert}'"
    "--bind 'C:kill-line+${to_insert}'"

    # Normal mode: list & preview navigation
    "--bind 'j:down,k:up,g:first,G:last'"
    "--bind 'J:preview-down,K:preview-up,?:toggle-preview'"
    "--bind 'y:execute-silent(printf %s {} | ${copy_cmd} >/dev/null 2>&1)'"
    "--bind 'space:toggle,q:abort,Q:abort'"

    # Normal mode: query cursor movement
    "--bind 'h:backward-char,l:forward-char'"
    "--bind 'w:forward-word,e:forward-word,b:backward-word'"
    "--bind '0:beginning-of-line,^:beginning-of-line,\$:end-of-line'"

    # Normal mode: query editing (kills go to yank ring so p restores them)
    "--bind 'x:delete-char,X:backward-delete-char'"
    "--bind 'D:kill-line,d:beginning-of-line+kill-line'"
    "--bind 'W:kill-word,B:backward-kill-word'"
    "--bind 'p:yank'"

    # Normal mode: swallow unmapped letters/digits so they do not pollute the query
    "--bind 'f,m,n,o,r,t,u,v,z:ignore'"
    "--bind 'E,F,H,L,M,N,O,P,R,T,U,V,Y,Z:ignore'"
    "--bind '1,2,3,4,5,6,7,8,9:ignore'"
  )

  export FZF_VI_MODE_OPTS="${(j: :)opts}"
}
