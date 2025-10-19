class UpdateDetailsWorker
  include Sidekiq::Worker

  sidekiq_options queue: 'default'

  def perform(package_id)
    package = Package.find_by_id(package_id)
    package&.(:update_details)
    package&.(:touch)
  end
end
