scriptencoding utf-8

if exists('g:loaded_vim_math')
  finish
endif

let s:root = expand('<sfile>:p:h:h')
let s:symbols = json_decode(join(readfile(s:root . '/abbreviations.json'), "\n"))
let s:symbols['!='] = '≠'
let s:symbols['varepsilon'] = 'ε'
execute 'source ' . fnameescape(s:root . '/autoload/vim_math/latex.vim')
let g:loaded_vim_math = 1

let s:tab_mapping = maparg('<Tab>', 'i', 0, 1)
let s:snippet_tab = has('nvim')
      \ && get(s:tab_mapping, 'desc', '') ==# 'vim.snippet.jump if active, otherwise <Tab>'
let s:last_auto_expansion = {}

function! s:DisplayMath(before) abort
  if a:before !~# '\m\$\$$'
    return [-1, '']
  endif

  " Pair from the start so a literal span keeps its own closing delimiter.
  let opening = -1
  let offset = 0
  while offset < strlen(a:before)
    let [token, start, end] = matchstrpos(a:before, '\m\\.\|\$\$', offset)
    if start < 0
      break
    endif
    let offset = end
    if token !=# '$$'
      continue
    endif
    if opening < 0
      let opening = start
    elseif end == strlen(a:before)
      let expression = strpart(a:before, opening + 2, start - opening - 2)
      return [opening, vim_math#latex#expand(expression, 0)]
    else
      let opening = -1
    endif
  endwhile
  return [-1, '']
endfunction

function! s:DelimitedMath(before, pattern) abort
  let math = matchlist(a:before, a:pattern)
  if empty(math)
    return [-1, '']
  endif
  return [strlen(a:before) - strlen(math[0]), vim_math#latex#expand(math[1], 0)]
endfunction

function! s:Replacement(before) abort
  let [start, symbol] = s:DisplayMath(a:before)
  if start >= 0
    return [start, symbol, -1]
  endif
  for pattern in [
        \ '\m\%([\\$]\)\@<!\$\(\%([^$\\]\|\\.\)\+\)\$$',
        \ '\m\\\@<!\\(\(.\{-}\)\\)$',
        \ ]
    let [start, symbol] = s:DelimitedMath(a:before, pattern)
    if start >= 0
      return [start, symbol, -1]
    endif
  endfor

  let start = match(a:before, '\m\\')
  while start >= 0
    if start == 0 || a:before[start - 1] !=# '\'
      let source = strpart(a:before, start)
      let lean = get(s:symbols, strpart(source, 1), '')
      let latex = vim_math#latex#expand(source, 1)
      if !empty(latex) && (empty(lean) || get(g:, 'vim_math_latex_first', 1))
        return [start, latex, -1]
      elseif !empty(lean)
        return [start, substitute(lean, '\V$CURSOR', '', ''), stridx(lean, '$CURSOR')]
      endif
    endif
    let start = match(a:before, '\m\\', start + 1)
  endwhile
  return [-1, '', -1]
endfunction

function! s:ReplaceBeforeCursor(line, offset, start, symbol, cursor) abort
  if empty(a:symbol)
    return 0
  endif
  let replacement = strpart(a:line, 0, a:start) . a:symbol . strpart(a:line, a:offset)
  if setline('.', replacement) != 0
    return 0
  endif
  " Vim and Neovim both use byte columns for cursor placement.
  call cursor(line('.'), a:start + (a:cursor < 0 ? strlen(a:symbol) : a:cursor) + 1)
  return 1
endfunction

function! s:InputState() abort
  return [bufnr('%'), win_getid(), b:changedtick, getpos('.')]
endfunction

function! s:ExpireAutoExpansion() abort
  if !empty(s:last_auto_expansion) && s:last_auto_expansion.state != s:InputState()
    let s:last_auto_expansion = {}
  endif
endfunction

function! s:CloseDisplayMath() abort
  let s:last_auto_expansion = {}
  if !pumvisible() && col('.') > 1
    let line = getline('.')
    let offset = col('.') - 1
    if line[offset - 1] ==# '$'
      let before = strpart(line, 0, offset) . '$'
      let [start, symbol] = s:DisplayMath(before)
      if s:ReplaceBeforeCursor(line, offset, start, symbol, -1)
        let s:last_auto_expansion = {
              \ 'start': start,
              \ 'source': strpart(before, start),
              \ 'state': s:InputState(),
              \ }
        return
      endif
    endif
  endif
  call feedkeys('$', 'int')
endfunction

function! s:Expand(use_tab) abort
  let previous = s:last_auto_expansion
  let s:last_auto_expansion = {}
  if a:use_tab && s:snippet_tab && luaeval('vim.snippet.active({ direction = 1 })')
    lua vim.snippet.jump(1)
    return
  endif

  if !pumvisible()
    let line = getline('.')
    let offset = col('.') - 1
    if !empty(previous) && previous.state == s:InputState()
      let [start, symbol, cursor] = [previous.start, previous.source, -1]
    else
      let [start, symbol, cursor] = s:Replacement(strpart(line, 0, offset))
    endif
    if s:ReplaceBeforeCursor(line, offset, start, symbol, cursor)
      return
    endif
  endif

  if a:use_tab
    call feedkeys("\<Tab>", 'in')
  endif
endfunction

inoremap <silent> <Plug>(VimMathExpand) <Cmd>call <SID>Expand(0)<CR>
if get(g:, 'vim_math_map_tab', 1) && (empty(s:tab_mapping) || s:snippet_tab)
  inoremap <silent> <Tab> <Cmd>call <SID>Expand(1)<CR>
endif
if get(g:, 'vim_math_auto_display', 1) && empty(maparg('$', 'i'))
  inoremap <silent> $ <Cmd>call <SID>CloseDisplayMath()<CR>
  augroup VimMathDisplay
    autocmd!
    autocmd CursorMovedI * call <SID>ExpireAutoExpansion()
    autocmd InsertEnter,InsertLeave,WinLeave,BufLeave * let s:last_auto_expansion = {}
  augroup END
endif
