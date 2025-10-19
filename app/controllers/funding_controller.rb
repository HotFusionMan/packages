class FundingController < ApplicationController
  def index
    @registries = Registry.order(Arel.sql("COALESCE((metadata ->> 'funded_packages_count')::text::integer, 0)").desc)
  end

  def show
    @registry = Registry.find_by_name!(params[:id])
    @pagy, @packages = pagy_countless(@registry.packages.with_funding.active.order(Arel.sql("(rankings->>'average')::text::float").asc))
  end

  def platforms
    @registries = Registry.order(Arel.sql("COALESCE((metadata ->> 'funded_packages_count')::text::integer, 0)").desc)
    @domains = Package.funding_domains.first(100)
  end
end
