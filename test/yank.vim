let s:suite = themis#suite('yank')
let s:assert = themis#helper('assert')

const s:base_url = 'https://github.com/owner/repo/blob/main/a.txt'

function s:wait_for(condition) abort
  for _ in range(100)
    if eval(a:condition)
      return
    endif
    sleep 10m
  endfor
  throw 'Timed out: ' .. a:condition
endfunction

function s:suite.before_each() abort
  let g:yank_remote_url#use_direct_hash = v:false
  let s:temp = resolve(tempname())
  call TestCreateRepository(s:temp, 'git@github.com:owner/repo.git')
  call writefile(['1', '2', '3', '4', '5'], s:temp .. '/a.txt')
  execute 'edit' fnameescape(s:temp .. '/a.txt')
  call cursor(1, 1)
  call setreg('"', '')
  call setreg('a', '')
endfunction

function s:suite.after_each() abort
  %bwipeout!
  unlet! g:yank_remote_url#use_direct_hash
  call delete(s:temp, 'rf')
endfunction

function s:suite.function_writes_to_the_default_register() abort
  call yank_remote_url#yank_url(2, 4)
  call s:assert.equals(getreg('"'), s:base_url .. '#L2+L4')
endfunction

function s:suite.function_writes_to_the_specified_register() abort
  execute "normal! \"a\<Cmd>call yank_remote_url#yank_url(1)\<CR>"
  call s:assert.equals(getreg('a'), s:base_url .. '#L1')
endfunction

function s:suite.command_yanks_the_current_line() abort
  call cursor(3, 1)
  YankRemoteURL
  call s:wait_for('!empty(getreg("\""))')
  call s:assert.equals(getreg('"'), s:base_url .. '#L3')
endfunction

function s:suite.command_yanks_the_range() abort
  2,4YankRemoteURL
  call s:wait_for('!empty(getreg("\""))')
  call s:assert.equals(getreg('"'), s:base_url .. '#L2+L4')
endfunction

function s:suite.auto_cache_follows_the_branch_on_entering_the_buffer() abort
  call yank_remote_url#_internal_enable_auto_cache()
  try
    call yank_remote_url#yank_url(1)
    call TestGit(s:temp, 'switch --quiet --create next')
    doautocmd BufEnter
    call s:wait_for('b:yank_remote_url_cache.current_branch ==# "next"')
  finally
    autocmd! yank_remote_url_origin.internal_augroup
  endtry
  call s:assert.equals(yank_remote_url#generate_url(1),
        \ 'https://github.com/owner/repo/blob/next/a.txt#L1')
endfunction
