class LostItem < ApplicationRecord
  include PhotoValidatable

  RETENTION_DAYS_AFTER_HANDOVER = 30

  belongs_to :staff
  belongs_to :handed_over_by_staff, class_name: "Staff", optional: true
  has_one_attached :photo

  scope :expired_handed_over, ->(now = Time.current) {
    where(status: "受け取り済み").where("handed_over_at <= ?", now - RETENTION_DAYS_AFTER_HANDOVER.days)
  }

  validates :name, presence: true
  validates :found_place, presence: true
  validates :recipient_student_number,
            presence: true,
            format: { with: /\A[0-9]{10}\z/, message: "は半角数字10桁で入力してください" },
            if: :handed_over?
  validates :recipient_name, presence: true, if: :handed_over?
  validate :photo_must_be_attached

  def self.purge_expired_handed_over!(now = Time.current)
    expired_handed_over(now).find_each(&:destroy!)
  end

  def handed_over?
    status == "受け取り済み"
  end

  def matching_missing_reports(candidates = MissingReport.order(created_at: :desc), limit: 5)
    item_area = extract_area(found_place)
    item_name = name.to_s.strip.downcase
    item_category = category.to_s.strip.downcase
    item_keywords = extract_keywords(feature)

    scored = candidates.filter_map do |report|
      score = 0

      report_name = report.name.to_s.strip.downcase
      if item_name.present? && report_name.present? &&
          (item_name.include?(report_name) || report_name.include?(item_name))
        score += 3
      end

      report_area = extract_area(report.lost_place)
      if item_area.present? && report_area.present? && item_area == report_area
        score += 2
      end

      report_category = report.category.to_s.strip.downcase
      if item_category.present? && report_category.present? &&
          (item_category.include?(report_category) || report_category.include?(item_category))
        score += 2
      end

      report_text = "#{report.feature} #{report.name}".downcase
      if item_keywords.any? { |kw| report_text.include?(kw) }
        score += 1
      end

      [score, report] if score > 0
    end

    scored
      .sort_by { |score, report| [-score, -(report.created_at&.to_i || 0)] }
      .first(limit)
      .map(&:last)
  end

  private

  def photo_must_be_attached
    errors.add(:photo, "を添付してください") unless photo.attached?
  end

  def extract_area(place_text)
    text = place_text.to_s.strip
    return nil if text.blank?

    PagesHelper::PLACE_AREAS.find { |area| text == area || text.start_with?("#{area} ") }
  end

  def extract_keywords(text)
    text.to_s.downcase.split(/[\s、,・\/]+/).select { |w| w.length >= 2 }
  end
end
