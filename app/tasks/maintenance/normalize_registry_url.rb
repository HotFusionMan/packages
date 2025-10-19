# frozen_literal_string: true

class Maintenance::NormalizeRegistryUrl < MaintenanceTasks::Task
  def collection
    Registry.all
  end

  def process(registry)
    registry.update(url: registry.normalize_url(url))
  end

  delegate :count, to: :collection
end

