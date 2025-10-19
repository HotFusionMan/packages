class InfrastructureController < ApplicationController
  def index
    @scope = Package.includes(:registry).active.top(1.05).order(Arel.sql("(rankings->>'average')::text::float").asc).limit(10_000)

    @all_registries = {}
    Registry.all.each { |r| @all_registries[r.id] = r }
    @registry_ids = @scope.group(:registry_id).select('*, COUNT(*)').order(Arel.sql('count').desc)
    @registries = @registry_ids.map{|id, count| [@all_registries[id], count]}

    if params[:registry]
      @registry = Registry.find_by_name!(params[:registry])
      @scope = @scope.where(registry_id: @registry.id)
    end

    @pagy, @packages = pagy_countless(@scope)
  end
end
