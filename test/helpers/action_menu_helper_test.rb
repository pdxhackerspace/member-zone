require 'test_helper'

class ActionMenuHelperTest < ActionView::TestCase
  test 'nothing to show renders nothing' do
    assert_nil(action_menu { |menu| menu.item 'Export', '/export', if: false })
    assert_nil(action_menu do |menu|
      menu.header 'Status changes'
      menu.divider
    end)
  end

  test 'one entry is a button at every width' do
    html = action_menu { |menu| menu.item 'Export', '/export' }

    assert_includes html, 'Export'
    assert_includes html, 'btn btn-outline-secondary btn-sm'
    assert_not_includes html, 'dropdown'
    assert_not_includes html, 'action-menu-inline'
  end

  test 'one entry stays a button when a row would otherwise use a menu' do
    html = action_menu(inline_up_to: 1) { |menu| menu.item 'Edit', '/edit' }

    assert_includes html, 'btn btn-outline-secondary btn-sm'
    assert_not_includes html, 'dropdown'
  end

  test 'a danger entry is an outline danger button with its confirm' do
    html = action_menu do |menu|
      menu.button 'Delete', '/delete', method: :delete, danger: true, confirm: 'Delete it?'
    end

    assert_includes html, 'btn btn-outline-danger btn-sm'
    assert_includes html, 'data-turbo-confirm="Delete it?"'
    assert_not_includes html, 'dropdown'
  end

  test 'two entries are inline on desktop and a menu below md' do
    html = action_menu do |menu|
      menu.item 'Export', '/export'
      menu.modal 'Import', '#importModal'
    end

    assert_includes html, 'action-menu-inline'
    assert_includes html, 'd-none d-md-flex'
    assert_includes html, 'd-md-none'
    assert_includes html, 'data-bs-toggle="dropdown"'
    assert_includes html, 'data-bs-target="#importModal"'
    assert_includes html, 'aria-label="More actions"'
  end

  test 'more entries than inline_up_to are a menu at every width' do
    html = action_menu do |menu|
      menu.item 'One', '/1'
      menu.item 'Two', '/2'
      menu.item 'Three', '/3'
      menu.item 'Four', '/4'
    end

    assert_includes html, 'dropdown-menu'
    assert_not_includes html, 'action-menu-inline'
    assert_not_includes html, 'd-md-none'
  end

  test 'a row keeps two entries in a menu' do
    html = action_menu(inline_up_to: 1, fixed: true) do |menu|
      menu.item 'Edit privileges', '/edit'
      menu.button 'Delete role', '/delete', method: :delete, danger: true
    end

    assert_includes html, 'dropdown-menu'
    assert_includes html, 'dropdown-item text-danger'
    assert_includes html, 'strategy'
    assert_includes html, 'fixed'
    assert_not_includes html, 'action-menu-inline'
  end

  test 'a header emptied by a privilege check is dropped, and so is its divider' do
    html = action_menu do |menu|
      menu.header 'Tools'
      menu.item 'Export', '/export', if: false
      menu.divider
      menu.button 'Delete', '/delete', method: :delete, danger: true
    end

    assert_not_includes html, 'Tools'
    assert_not_includes html, 'dropdown-divider'
    assert_not_includes html, 'Export'
    assert_includes html, 'btn btn-outline-danger btn-sm'
    assert_not_includes html, 'dropdown-menu'
  end

  test 'a nil label is not an entry' do
    html = action_menu do |menu|
      menu.item nil, '/nope'
      menu.button 'Keep', '/keep', method: :post
    end

    assert_includes html, 'Keep'
    assert_not_includes html, 'dropdown'
  end

  test 'danger buttons follow the others in the inline row' do
    html = action_menu do |menu|
      menu.button 'Delete', '/delete', method: :delete, danger: true
      menu.item 'Export', '/export'
    end

    inline = html[html.index('action-menu-inline')...html.index('dropdown')]
    assert_operator inline.index('Export'), :<, inline.index('Delete')
    assert_includes inline, 'ms-2'
    assert_includes inline, 'btn-outline-danger'
  end

  test 'a disabled danger entry is a disabled button with its title' do
    html = action_menu do |menu|
      menu.button 'Delete', nil, danger: true, disabled: true, title: 'Used by Trusted admins.'
    end

    assert_includes html, 'btn btn-outline-danger btn-sm'
    assert_includes html, 'disabled'
    assert_includes html, 'Used by Trusted admins.'
    assert_not_includes html, 'dropdown'
  end

  test 'turbo false keeps the confirm on a form turbo will not see' do
    html = action_menu do |menu|
      menu.button 'Delete', '/delete', method: :delete, confirm: 'Delete it?', turbo: false
    end

    assert_includes html, 'data-turbo="false"'
    assert_includes html, 'data-confirm-message="Delete it?"'
    assert_includes html, 'return confirm(this.dataset.confirmMessage);'
    assert_not_includes html, 'data-turbo-confirm'
  end

  test 'an action key is rendered on the entry and the wrapper' do
    html = action_menu(html: { data: { action_key: 'members.actions' } }) do |menu|
      menu.button 'Sponsor...', '/sponsor', method: :post, action_key: 'members.sponsor'
    end

    assert_includes html, 'data-action-key="members.actions"'
    assert_includes html, 'data-action-key="members.sponsor"'
    assert_not_includes html, 'dropdown-menu'
  end
end
