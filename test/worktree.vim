let s:suite = themis#suite('worktree')
let s:assert = themis#helper('assert')

function s:generate_url(dir) abort
  execute 'edit' fnameescape(a:dir .. '/a.txt')
  return yank_remote_url#generate_url(1)
endfunction

function s:suite.before_each() abort
  let s:temp = tempname()->resolve()
  let s:main = s:temp .. '/main'
  call TestCreateRepository(s:main, 'git@github.com:owner/repo.git')
endfunction

function s:suite.after_each() abort
  %bwipeout!
  unlet! g:yank_remote_url#use_direct_hash
  call delete(s:temp, 'rf')
endfunction

function s:suite.uses_the_commit_of_a_regular_repository() abort
  call s:assert.equals(s:generate_url(s:main),
        \ 'https://github.com/owner/repo/blob/' .. TestGit(s:main, 'rev-parse HEAD') .. '/a.txt#L1')
endfunction

function s:suite.accepts_pattern_characters_in_the_repository_path() abort
  let g:yank_remote_url#use_direct_hash = v:false
  const l:repository = s:temp .. '/a[1]~b.*'
  call TestCreateRepository(l:repository, 'git@github.com:owner/repo.git')
  call s:assert.equals(s:generate_url(l:repository),
        \ 'https://github.com/owner/repo/blob/main/a.txt#L1')
endfunction

function s:suite.uses_the_commit_of_a_worktree_inside_the_repository() abort
  const l:worktree = s:main .. '/.wt/x'
  call TestGit(s:main, 'worktree add --quiet -b feat/x .wt/x')
  call TestGit(l:worktree, 'commit --quiet --allow-empty --message=x')
  call s:assert.equals(s:generate_url(l:worktree),
        \ 'https://github.com/owner/repo/blob/' .. TestGit(l:worktree, 'rev-parse HEAD') .. '/a.txt#L1')
endfunction

function s:suite.uses_the_branch_of_a_worktree_outside_the_repository() abort
  let g:yank_remote_url#use_direct_hash = v:false
  call TestGit(s:main, 'worktree add --quiet -b feat/y ../outside')
  call s:assert.equals(s:generate_url(s:temp .. '/outside'),
        \ 'https://github.com/owner/repo/blob/feat/y/a.txt#L1')
endfunction

function s:suite.uses_the_remote_of_a_submodule() abort
  let g:yank_remote_url#use_direct_hash = v:false
  call TestCreateRepository(s:temp .. '/lib', 'git@github.com:owner/lib.git')
  call TestGit(s:main, 'submodule --quiet add ' .. shellescape(s:temp .. '/lib') .. ' sub')
  call TestGit(s:main .. '/sub', 'remote set-url origin git@github.com:owner/lib.git')
  call s:assert.equals(s:generate_url(s:main .. '/sub'),
        \ 'https://github.com/owner/lib/blob/main/a.txt#L1')
endfunction

function s:suite.uses_the_commit_as_the_branch_of_a_detached_worktree() abort
  let g:yank_remote_url#use_direct_hash = v:false
  call TestGit(s:main, 'worktree add --quiet --detach ../detached')
  call s:assert.equals(s:generate_url(s:temp .. '/detached'),
        \ 'https://github.com/owner/repo/blob/' .. TestGit(s:main, 'rev-parse HEAD') .. '/a.txt#L1')
endfunction

function s:suite.uses_the_commit_of_a_worktree_with_packed_refs() abort
  const l:worktree = s:temp .. '/packed'
  call TestGit(s:main, 'worktree add --quiet -b feat/z ../packed')
  call TestGit(l:worktree, 'commit --quiet --allow-empty --message=z')
  call TestGit(s:main, 'pack-refs --all')
  call s:assert.equals(s:generate_url(l:worktree),
        \ 'https://github.com/owner/repo/blob/' .. TestGit(l:worktree, 'rev-parse HEAD') .. '/a.txt#L1')
endfunction
