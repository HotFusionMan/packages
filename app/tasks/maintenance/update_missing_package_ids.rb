# frozen_string_literal: true

class Maintenance::UpdateMissingPackageIds < MaintenanceTasks::Task
  after_start :get_registries

  def get_registries
    @registries = Registry.all.order('packages_count DESC').to_a
    @processed_packages = {}
  end

  def collection
    Dependency.without_package.order('id DESC')
  end
  delegate :count, to: :collection

  def process(dependency)
    registry = @registries.find { |r| r.ecosystem == dependency.ecosystem }
    return unless registry

    # Modify the cache key to include both the registry id and the package name
    cache_key = "#{registry.id}_#{dependency.package_name}"

    # Directly assign the result of the lookup to the cache, caching nil results as well
    package_id = @processed_packages[cache_key] = @processed_packages.fetch(cache_key) do
      registry.packages.find_by(name: dependency.package_name)&.id
    end

    return unless package_id
    dependency.update_column(:package_id, package_id)
  end
end
