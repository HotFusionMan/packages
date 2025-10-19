require "test_helper"

class Maintenance::NormalizeRegistryUrlTest < ActiveSupport::TestCase
  test '#collection' do
    Registry.delete_all
    registry = Registry.create(name: 'a name', url: 'a.url', ecosystem: 'an_ecosystem')
    registry.update_column(:url, 'a.url/////')
    assert_equal [registry], Maintenance::NormalizeRegistryUrlTest.new.collection.to_a
  end

  test '#process' do
    Registry.delete_all
    registry = Registry.create(name: 'a name', url: 'a.url', ecosystem: 'an_ecosystem')
    registry.update_column(:url, 'a.url/////')
    Maintenance::NormalizeRegistryUrlTest.new.process(registry)
    assert_equal 'a.url', registry.reload.url
  end
end

