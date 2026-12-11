class LostItem < ApplicationRecord
  include PhotoValidatable

  RETENTION_DAYS_AFTER_HANDOVER = 30

  belongs_to :staff
  has_one_attached :photo

  scope :expired_handed_over, ->(now = Time.current) {
    where(status: "受け取り済み").where("handed_over_at <= ?", now - RETENTION_DAYS_AFTER_HANDOVER.days)
  }

  validates :name, presence: true
  validates :found_place, presence: true
  validate :photo_must_be_attached

  def self.purge_expired_handed_over!(now = Time.current)
    expired_handed_over(now).find_each(&:destroy!)
  end

  private

  def photo_must_be_attached
    errors.add(:photo, "を添付してください") unless photo.attached?
  end
end
