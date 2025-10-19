require 'matrix'

class CriticalController < ApplicationController
  EXCLUDED_ECOSYSTEMS = ['puppet', 'homebrew', 'nuget', 'docker'].freeze
  EXCLUDED_REGISTRY_IDS = Registry.where(ecosystem: EXCLUDED_ECOSYSTEMS).pluck(:id).freeze
  VALID_COMPARISON_FIELDS_FOR_SCATTER = ['dependent_repos_count', 'stargazers_count', 'forks_count', 'dependent_packages_count', 'docker_downloads_count', 'docker_dependents_count'].freeze
  MAX_PACKAGES_FOR_SCATTER = 9000
  VALID_SORT_FIELDS_FOR_SOLE_MAINTAINERS = ['stargazers_count', 'name', 'versions_count', 'latest_release_published_at', 'dependent_packages_count', 'dependent_repos_count', 'downloads', 'maintainers_count', 'downloads'].freeze

  def index
    scope = Package.critical.includes(:registry)

    @registry = Registry.find_by_name!(params[:registry]) if params[:registry]

    scope = scope.where(registry_id: @registry.id) if @registry

    scope = apply_sorting_and_ordering_to_scope(scope:)

    @pagy, @packages = pagy(scope)
    
    @registries = Package.critical.group(:registry_id).select('*, COUNT(*) AS count').order(Arel.sql('count'))
  end

  def scatter
    @comparison_field = permit_scatter_params[:comparison_field].presence || 'dependent_repos_count'
    unless VALID_COMPARISON_FIELDS_FOR_SCATTER.include?(@comparison_field)
      return render json: { error: 'Invalid comparison field' }, status: :bad_request
    end

    scope = Package.critical.where.not(registry_id: EXCLUDED_REGISTRY_IDS).where('packages.downloads > 0').includes(:registry).select('registry_id, packages.downloads, packages.dependent_repos_count, packages.dependent_packages_count, packages.docker_downloads_count, packages.docker_dependents_count, packages.repo_metadata')

    @registry = Registry.find_by_name!(params[:registry]) if params[:registry]

    scope = scope.where(registry_id: @registry.id) if @registry

    scope = apply_sorting_and_ordering_to_scope(scope:)

    @packages = scope.limit(MAX_PACKAGES_FOR_SCATTER)

    values = @packages.map { |pkg| [pkg.downloads, pkg.send(@comparison_field)] }.select { |x, y| x&.positive? && y&.positive? }

    effective_number_of_packages = values.size
    if effective_number_of_packages >= 2
      x_values, y_values = values.transpose
      mean_x = x_values.sum / effective_number_of_packages
      mean_y = y_values.sum / effective_number_of_packages

      covariance = x_values.zip(y_values).sum { |x, y| (x - mean_x) * (y - mean_y) } / effective_number_of_packages
      std_x = Math.sqrt(x_values.sum { |x| (x - mean_x) ** 2 } / effective_number_of_packages)
      std_y = Math.sqrt(y_values.sum { |y| (y - mean_y) ** 2 } / effective_number_of_packages)

      @correlation_coefficient = (std_x > 0 && std_y > 0) ? (covariance / (std_x * std_y)) : nil
    else
      @correlation_coefficient = nil
    end

    @registries = Package.where.not(registry_id: EXCLUDED_REGISTRY_IDS).critical.where('packages.downloads > 0').group(:registry_id).select('*, COUNT(*) AS count').order(Arel.sql('count'))
  end

  def sole_maintainers
    scope = Package.critical.where(maintainers_count: 1).active.with_issue_metadata.sole_maintainer.includes(:registry, :maintainers)

    @registry = Registry.find_by_name!(params[:registry]) if params[:registry]

    scope = scope.where(registry_id: @registry.id) if @registry

    scope = apply_sorting_and_ordering_to_scope(scope:, valid_sort_fields: VALID_SORT_FIELDS_FOR_SOLE_MAINTAINERS, order_by: :order_by_maintainer_count_asc)

    @pagy, @packages = pagy(scope)

    @registries = Package.critical.where(maintainers_count: 1).active.with_issue_metadata.sole_maintainer.group(:registry).count.sort_by{|r, c| c}
  end

  private

  def permit_scatter_params
    params.permit(:comparison_field)
  end

  def apply_sorting_and_ordering_to_scope(scope:, valid_sort_fields: nil, order_by: nil)
    if params[:sort].present? || params[:order].present?
      sort = params[:sort].presence || 'downloads'

      if valid_sort_fields && valid_sort_fields.include?(sort)
        sort = "(repo_metadata ->> 'stargazers_count')::text::integer" if params[:sort] == 'stargazers_count'
      elsif valid_sort_fields.nil?
        case params[:sort]
        when 'stargazers_count'
          sort = "(repo_metadata ->> 'stargazers_count')::text::integer"
        when 'forks_count'
          sort = "(repo_metadata ->> 'forks_count')::text::integer"
        end
      else
        sort = 'downloads'
      end

      if params[:order] == 'asc'
        scope.order(Arel.sql(sort).asc.nulls_last)
      else
        scope.order(Arel.sql(sort).desc.nulls_last)
      end
    else
      if order_by
        scope.__send__(order_by).order('downloads DESC nulls last')
      else
        scope.order('downloads DESC nulls last')
      end
    end
  end
end
