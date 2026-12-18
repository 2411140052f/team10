class PurgeExpiredMissingReportsJob < ApplicationJob
  queue_as :default

  def perform
    MissingReport.purge_expired!
  end
end
