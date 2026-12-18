class MissingReport < ApplicationRecord
  include PhotoValidatable

  RETENTION_DAYS = 120

  has_one_attached :photo
  has_many :deletion_requests, dependent: :destroy

  scope :expired, ->(now = Time.current) {
    where("created_at <= ?", now - RETENTION_DAYS.days)
  }

  validates :name, presence: true, length: { maximum: 39, message: "は39文字以内で入力してください" }
  validates :feature, length: { maximum: 39, message: "は39文字以内で入力してください" }
  validates :lost_place, presence: true

  before_create :assign_code

  def self.purge_expired!(now = Time.current)
    expired(now).find_each(&:destroy!)
  end

  private

  def assign_code
    self.code = CodeSequence.next_value_for("missing_reports", fallback_max: self.class.maximum(:code) || 0)
  end
end
