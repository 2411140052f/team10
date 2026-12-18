class PurgeExpiredLostItemsJob < ApplicationJob
  queue_as :default

  def perform
    LostItem.purge_expired_handed_over!
  end
end
