class PagesController < ApplicationController
  STAFF_LOGIN_GATE_PASSWORD = "abcd1234"

  before_action :require_staff, only: %i[lost_item_registration create_lost_item handover_registration update_lost_item_status destroy_missing_report]
  before_action :require_staff_login_gate, only: %i[create_staff_session create_staff]
  before_action :purge_expired_lost_items, only: %i[home handover_registration]
  before_action :purge_expired_missing_reports, only: %i[missing_reports handover_registration create_lost_item]

  def home
    @lost_items = LostItem.includes(photo_attachment: :blob).order(found_at: :desc, created_at: :desc)

    if params[:name].present?
      @lost_items = @lost_items.where("name LIKE ?", "%#{sanitize_like(params[:name])}%")
    end
    if params[:feature].present?
      @lost_items = @lost_items.where("feature LIKE ?", "%#{sanitize_like(params[:feature])}%")
    end
    if params[:status].present? && %w[受け取り前 受け取り済み].include?(params[:status])
      @lost_items = @lost_items.where(status: params[:status])
    end
    if params[:found_at].present?
      begin
        date = Date.parse(params[:found_at])
        @lost_items = @lost_items.where(found_at: date.all_day)
      rescue Date::Error
        # Ignore malformed date filters instead of returning an error.
      end
    end
    @found_place_area, @found_place_detail = extract_place_parts(
      area: params[:found_place_area],
      detail: params[:found_place_detail],
      combined: params[:found_place]
    )
    if @found_place_area.present?
      @lost_items = @lost_items.where("found_place LIKE ?", "%#{sanitize_like(@found_place_area)}%")
      @lost_items = @lost_items.where("found_place LIKE ?", "%#{sanitize_like(@found_place_detail)}%") if @found_place_detail.present?
    elsif params[:found_place].present?
      @lost_items = @lost_items.where("found_place LIKE ?", "%#{sanitize_like(params[:found_place])}%")
    end
    if params[:category].present?
      @lost_items = @lost_items.where("category LIKE ?", "%#{sanitize_like(params[:category])}%")
    end
    case params[:sort]
    when "place"
      @lost_items = @lost_items.reorder(found_place: :asc)
    when "category"
      @lost_items = @lost_items.reorder(category: :asc)
    else
      @lost_items = @lost_items.reorder(found_at: :desc, created_at: :desc)
    end
  end

  def missing_reports
    @missing_reports = MissingReport.includes(photo_attachment: :blob).order(code: :asc)

    if params[:name].present?
      @missing_reports = @missing_reports.where("name LIKE ?", "%#{sanitize_like(params[:name])}%")
    end
    @lost_place_area, @lost_place_detail = extract_place_parts(
      area: params[:lost_place_area],
      detail: params[:lost_place_detail],
      combined: params[:lost_place]
    )
    if @lost_place_area.present?
      @missing_reports = @missing_reports.where("lost_place LIKE ?", "%#{sanitize_like(@lost_place_area)}%")
      @missing_reports = @missing_reports.where("lost_place LIKE ?", "%#{sanitize_like(@lost_place_detail)}%") if @lost_place_detail.present?
    elsif params[:lost_place].present?
      @missing_reports = @missing_reports.where("lost_place LIKE ?", "%#{sanitize_like(params[:lost_place])}%")
    end
    if params[:feature].present?
      @missing_reports = @missing_reports.where("feature LIKE ?", "%#{sanitize_like(params[:feature])}%")
    end
    if params[:lost_at].present?
      begin
        date = Date.parse(params[:lost_at])
        @missing_reports = @missing_reports.where(lost_at: date.all_day)
      rescue Date::Error
        # Ignore malformed date filters instead of returning an error.
      end
    end
    if params[:code].present?
      @missing_reports = @missing_reports.where(code: params[:code])
    end
  end

  def missing_report_registration
    @missing_report = MissingReport.new
    @deletion_request = DeletionRequest.new
    @deletion_code = params[:deletion_code]
  end

  def create_missing_report
    @missing_report = MissingReport.new(missing_report_params)
    @deletion_request = DeletionRequest.new

    if @missing_report.save
      redirect_to missing_reports_path, notice: "捜索願を登録しました（ID: #{@missing_report.code}）"
    else
      flash.now[:alert] = @missing_report.errors.full_messages.to_sentence
      render :missing_report_registration, status: :unprocessable_entity
    end
  end

  def staff_login
    return redirect_to(lost_item_registration_path) if current_staff

    @staff_login_unlocked = session[:staff_login_unlocked] == true
    @new_staff = Staff.new
  end

  def verify_staff_login_gate
    return redirect_to(lost_item_registration_path) if current_staff

    input_password = params[:gate_password].to_s
    if valid_gate_password?(input_password)
      session[:staff_login_unlocked] = true
      redirect_to staff_login_path, notice: "アクセス認証に成功しました。ログインまたは新規登録を行ってください。"
    else
      @staff_login_unlocked = false
      @new_staff = Staff.new
      flash.now[:alert] = "アクセスパスワードが正しくありません"
      render :staff_login, status: :unprocessable_entity
    end
  end

  def create_staff_session
    username = params[:username].to_s.strip
    staff = Staff.find_by(username: username)

    if staff&.authenticate(params[:password])
      reset_session
      session[:staff_id] = staff.id
      redirect_to lost_item_registration_path, notice: "ログインしました"
    else
      @staff_login_unlocked = true
      @new_staff = Staff.new
      flash.now[:alert] = "ユーザー名またはパスワードが正しくありません"
      render :staff_login, status: :unprocessable_entity
    end
  end

  def create_staff
    @new_staff = Staff.new(staff_params)
    @new_staff.role = "staff"

    if @new_staff.save
      reset_session
      session[:staff_id] = @new_staff.id
      redirect_to lost_item_registration_path, notice: "職員アカウントを登録し、ログインしました"
    else
      @staff_login_unlocked = true
      flash.now[:alert] = @new_staff.errors.full_messages.to_sentence
      render :staff_login, status: :unprocessable_entity
    end
  end

  def destroy_staff_session
    reset_session
    redirect_to root_path, status: :see_other, notice: "ログアウトしました"
  end

  def lost_item_registration
    @lost_item = LostItem.new
  end

  def create_lost_item
    @lost_item = LostItem.new(lost_item_params)
    @lost_item.staff = current_staff
    @lost_item.status = "受け取り前"

    if @lost_item.save
      matches = @lost_item.matching_missing_reports
      notice_message = if matches.any?
        "忘れ物を登録しました（一致する可能性のある捜索願が#{matches.size}件あります。受け渡し登録画面で確認できます）"
      else
        "忘れ物を登録しました"
      end
      redirect_to root_path, notice: notice_message
    else
      flash.now[:alert] = @lost_item.errors.full_messages.to_sentence
      render :lost_item_registration, status: :unprocessable_entity
    end
  end

  def handover_registration
    @lost_items = LostItem.includes(:handed_over_by_staff, photo_attachment: :blob).order(created_at: :desc)
    @deletion_requests = DeletionRequest.includes(:missing_report).order(created_at: :desc)
    all_reports = MissingReport.order(created_at: :desc).to_a
    @matching_reports_by_item = @lost_items.each_with_object({}) do |item, hash|
      hash[item.id] = item.handed_over? ? [] : item.matching_missing_reports(all_reports)
    end
  end

  def create_deletion_request
    @missing_report = MissingReport.new
    code = params.dig(:deletion_request, :missing_report_code) ||
      params.dig(:deletion_request, :code) ||
      params[:missing_report_code] ||
      params[:code]
    @deletion_code = code

    request_params = params[:deletion_request] || params
    request_params = ActionController::Parameters.new(request_params) unless request_params.respond_to?(:permit)

    @deletion_request = DeletionRequest.new(
      student_number: request_params[:student_number],
      name: request_params[:name]
    )

    unless code.to_s.match?(/\A[0-9]+\z/)
      flash.now[:alert] = "捜索願IDは数字で入力してください"
      render :missing_report_registration, status: :unprocessable_entity
      return
    end

    report = MissingReport.find_by(code: code.to_i)
    @deletion_request.missing_report = report

    if report && @deletion_request.save
      redirect_to missing_report_registration_path, notice: "削除申請を送信しました"
    else
      flash.now[:alert] = if report
        @deletion_request.errors.full_messages.to_sentence
      else
        "一致する捜索願IDがありません"
      end
      render :missing_report_registration, status: :unprocessable_entity
    end
  end

  def update_lost_item_status
    lost_item = LostItem.find(params[:id])

    if params[:status] == "受け取り前"
      if lost_item.update(
        status: "受け取り前",
        handed_over_at: nil,
        recipient_student_number: nil,
        recipient_name: nil,
        handed_over_by_staff: nil
      )
        redirect_to handover_registration_path, notice: "落とし物ID #{lost_item.id} を受け取り前に戻しました"
      else
        redirect_to handover_registration_path, alert: lost_item.errors.full_messages.to_sentence
      end
    elsif lost_item.update(
      status: "受け取り済み",
      handed_over_at: Time.current,
      recipient_student_number: params[:recipient_student_number].to_s.strip,
      recipient_name: params[:recipient_name].to_s.strip,
      handed_over_by_staff: current_staff
    )
      redirect_to handover_registration_path, notice: "落とし物ID #{lost_item.id} を受け取り済みに変更しました"
    else
      redirect_to handover_registration_path, alert: lost_item.errors.full_messages.to_sentence
    end
  end

  def destroy_missing_report
    missing_report = MissingReport.find_by(code: params[:code].to_i)

    if missing_report
      missing_report.destroy!
      redirect_to handover_registration_path, notice: "捜索願ID #{params[:code]} を削除しました"
    else
      redirect_to handover_registration_path, alert: "一致する捜索願IDがありません"
    end
  end

  private

  def purge_expired_lost_items
    LostItem.purge_expired_handed_over!
  end

  def purge_expired_missing_reports
    MissingReport.purge_expired!
  end

  def require_staff_login_gate
    return if session[:staff_login_unlocked] == true

    redirect_to staff_login_path, alert: "アクセスパスワードを入力してください"
  end

  def valid_gate_password?(input)
    expected = STAFF_LOGIN_GATE_PASSWORD
    return false unless input.bytesize == expected.bytesize

    ActiveSupport::SecurityUtils.secure_compare(input, expected)
  end

  def staff_params
    sp = params[:staff] || params
    sp = ActionController::Parameters.new(sp) unless sp.respond_to?(:permit)
    sp.permit(:username, :password, :password_confirmation)
  end

  def lost_item_params
    item_params = params[:lost_item] || params
    item_params = ActionController::Parameters.new(item_params) unless item_params.respond_to?(:permit)
    permitted = item_params.permit(:name, :found_place, :found_at, :feature, :category, :photo)

    area = item_params[:found_place_area].to_s.strip
    detail = item_params[:found_place_detail].to_s.strip
    if area.present?
      permitted[:found_place] = [area, detail].reject(&:blank?).join(" ")
    end

    permitted
  end

  def missing_report_params
    report_params = params[:missing_report] || params
    report_params = ActionController::Parameters.new(report_params) unless report_params.respond_to?(:permit)
    permitted = report_params.permit(:name, :lost_place, :lost_at, :feature, :category, :photo)

    area = report_params[:lost_place_area].to_s.strip
    detail = report_params[:lost_place_detail].to_s.strip
    if area.present?
      permitted[:lost_place] = [area, detail].reject(&:blank?).join(" ")
    end

    permitted
  end

  def extract_place_parts(area:, detail:, combined:)
    area_str = area.to_s.strip
    detail_str = detail.to_s.strip

    if area_str.present? && PagesHelper::PLACE_AREAS.include?(area_str)
      [area_str, detail_str]
    else
      helpers.split_place(combined)
    end
  end

  def sanitize_like(value)
    ActiveRecord::Base.sanitize_sql_like(value.to_s)
  end
end
