let s:suite = themis#suite('generate_url')
let s:assert = themis#helper('assert')

function s:git(dir, args) abort
  const l:output = system(printf(
        \ 'git -C %s -c user.name=test -c user.email=test@example.com -c commit.gpgsign=false -c core.hooksPath=/dev/null -c protocol.file.allow=always %s',
        \ shellescape(a:dir), a:args))
  if v:shell_error
    throw l:output
  endif
  return trim(l:output)
endfunction

function s:create_repository(dir, url) abort
  call mkdir(a:dir, 'p')
  call s:git(a:dir, 'init --quiet --initial-branch=main')
  call s:git(a:dir, 'remote add origin ' .. a:url)
  call writefile(['a'], a:dir .. '/a.txt')
  call s:git(a:dir, 'add a.txt')
  call s:git(a:dir, 'commit --quiet --message=init')
endfunction

function s:generate_url(dir) abort
  execute 'edit' fnameescape(a:dir .. '/a.txt')
  return yank_remote_url#generate_url(1)
endfunction

function s:suite.before_each() abort
  let s:temp = resolve(tempname())
  let s:main = s:temp .. '/main'
  call s:create_repository(s:main, 'git@github.com:owner/repo.git')
endfunction

function s:suite.after_each() abort
  %bwipeout!
  unlet! g:yank_remote_url#use_direct_hash
  call delete(s:temp, 'rf')
endfunction

function s:suite.uses_the_commit_of_a_regular_repository() abort
  call s:assert.equals(s:generate_url(s:main),
        \ 'https://github.com/owner/repo/blob/' .. s:git(s:main, 'rev-parse HEAD') .. '/a.txt#L1')
endfunction

function s:suite.uses_the_commit_of_a_worktree_inside_the_repository() abort
  const l:worktree = s:main .. '/.wt/x'
  call s:git(s:main, 'worktree add --quiet -b feat/x .wt/x')
  call s:git(l:worktree, 'commit --quiet --allow-empty --message=x')
  call s:assert.equals(s:generate_url(l:worktree),
        \ 'https://github.com/owner/repo/blob/' .. s:git(l:worktree, 'rev-parse HEAD') .. '/a.txt#L1')
endfunction

function s:suite.uses_the_branch_of_a_worktree_outside_the_repository() abort
  let g:yank_remote_url#use_direct_hash = v:false
  call s:git(s:main, 'worktree add --quiet -b feat/y ../outside')
  call s:assert.equals(s:generate_url(s:temp .. '/outside'),
        \ 'https://github.com/owner/repo/blob/feat/y/a.txt#L1')
endfunction

function s:suite.uses_the_remote_of_a_submodule() abort
  let g:yank_remote_url#use_direct_hash = v:false
  call s:create_repository(s:temp .. '/lib', 'git@github.com:owner/lib.git')
  call s:git(s:main, 'submodule --quiet add ' .. shellescape(s:temp .. '/lib') .. ' sub')
  call s:git(s:main .. '/sub', 'remote set-url origin git@github.com:owner/lib.git')
  call s:assert.equals(s:generate_url(s:main .. '/sub'),
        \ 'https://github.com/owner/lib/blob/main/a.txt#L1')
endfunction

function s:suite.uses_the_commit_as_the_branch_of_a_detached_worktree() abort
  let g:yank_remote_url#use_direct_hash = v:false
  call s:git(s:main, 'worktree add --quiet --detach ../detached')
  call s:assert.equals(s:generate_url(s:temp .. '/detached'),
        \ 'https://github.com/owner/repo/blob/' .. s:git(s:main, 'rev-parse HEAD') .. '/a.txt#L1')
endfunction

function s:suite.uses_the_commit_of_a_worktree_with_packed_refs() abort
  const l:worktree = s:temp .. '/packed'
  call s:git(s:main, 'worktree add --quiet -b feat/z ../packed')
  call s:git(l:worktree, 'commit --quiet --allow-empty --message=z')
  call s:git(s:main, 'pack-refs --all')
  call s:assert.equals(s:generate_url(l:worktree),
        \ 'https://github.com/owner/repo/blob/' .. s:git(l:worktree, 'rev-parse HEAD') .. '/a.txt#L1')
endfunction
