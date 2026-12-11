module PhotoValidatable
  extend ActiveSupport::Concern

  ALLOWED_PHOTO_CONTENT_TYPES = %w[image/jpeg image/png image/gif image/webp].freeze
  MAX_PHOTO_BYTE_SIZE = 5.megabytes

  included do
    validate :validate_photo
  end

  private

  def validate_photo
    return unless photo.attached?

    unless ALLOWED_PHOTO_CONTENT_TYPES.include?(photo.blob.content_type)
      errors.add(:photo, "はJPEG、PNG、GIF、WebP形式の画像をアップロードしてください")
    end

    if photo.blob.byte_size > MAX_PHOTO_BYTE_SIZE
      errors.add(:photo, "は5MB以下の画像をアップロードしてください")
    end
  end
end
