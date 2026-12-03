" vim-test runner for Vite+ (`vp test`), a wrapper around Vitest.
"
" The stock Vitest runner only detects a test file when it imports from
" 'vitest' or package.json lists `vitest`. Vite+ projects import from
" 'vite-plus/test' and depend on `vite-plus`, so they show "Not a test file".
" `vp test` forwards Vitest's CLI, so argument building is reused from Vitest,
" except the nearest-test name: Vitest v5 (bundled by Vite+) matches `-t`
" against the full name joined with " > ", not with spaces.

if !exists('g:test#javascript#viteplus#file_pattern')
  let g:test#javascript#viteplus#file_pattern = '\v(__tests__/.*|(spec|test))\.(js|jsx|ts|tsx)$'
endif

function! test#javascript#viteplus#test_file(file) abort
  return a:file =~# g:test#javascript#viteplus#file_pattern
    \ && (test#javascript#has_import(a:file, 'vite-plus/test')
    \     || test#javascript#has_package('vite-plus'))
endfunction

function! test#javascript#viteplus#build_position(type, position) abort
  if a:type ==# 'nearest'
    let name = s:nearest_test(a:position)
    if !empty(name)
      let name = '-t '.shellescape(escape(name, '()[]'), 1)
    endif
    return ['run', name, shellescape(a:position['file'])]
  endif
  return test#javascript#vitest#build_position(a:type, a:position)
endfunction

function! s:nearest_test(position) abort
  let name = test#base#nearest_test(a:position, g:test#javascript#patterns)
  return test#base#escape_regex(join(name['namespace'] + name['test'], ' > '))
endfunction

" `vp` forces ANSI color even when stdout is piped, so strategies that capture
" output into the quickfix list (dispatch, make, asyncrun) get raw escape codes.
" vim-test only disables color for the basic strategy in a GUI.
" `--no-color` only reaches the main process: assertion diffs are rendered in
" test workers, which still color them when run in a tmux pane. NO_COLOR is
" inherited by the workers, so the executable sets it too.
function! test#javascript#viteplus#build_args(args, color) abort
  return test#javascript#vitest#build_args(a:args, a:color && !s:captures_output())
endfunction

function! s:captures_output() abort
  let strategy = get(g:, 'test#strategy', '')
  return type(strategy) == v:t_string
    \ && strategy =~# '\v^(dispatch|dispatch_background|make|make_bang|asyncrun|asyncrun_background)$'
endfunction

function! test#javascript#viteplus#executable() abort
  let env = s:captures_output() ? 'NO_COLOR=1 ' : ''
  if filereadable('node_modules/.bin/vp')
    return env.'node_modules/.bin/vp test'
  endif
  return env.'vp test'
endfunction
