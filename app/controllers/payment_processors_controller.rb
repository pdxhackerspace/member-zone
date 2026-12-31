class PaymentProcessorsController < AuthenticatedController
  before_action -> { require_privilege!(:'payments.manage_processors') }
  before_action :set_payment_processor, only: %i[show edit update toggle refresh_stats check_webhooks]

  def index
    @payment_processors = PaymentProcessor.ordered
  end

  def show
    @recharge_webhook_health = stored_webhook_health if @payment_processor.key == 'recharge'
  end

  def edit; end

  def update
    if @payment_processor.update(payment_processor_params)
      redirect_to payment_processors_path, notice: "#{@payment_processor.name} settings updated."
    else
      render :edit, status: :unprocessable_content
    end
  end

  def toggle
    @payment_processor.update!(enabled: !@payment_processor.enabled)
    @payment_processor.update!(sync_status: 'disabled') unless @payment_processor.enabled?
    status = @payment_processor.enabled? ? 'enabled' : 'disabled'
    redirect_to payment_processors_path, notice: "#{@payment_processor.name} has been #{status}."
  end

  def check_webhooks
    unless @payment_processor.key == 'recharge'
      redirect_to payment_processor_path(@payment_processor), alert: 'Webhook checks are only for Recharge.'
      return
    end

    result = Recharge::WebhookRegistry.call
    if result.ok?
      redirect_to payment_processor_path(@payment_processor), notice: 'Recharge webhooks match the expected topics.'
    else
      redirect_to payment_processor_path(@payment_processor),
                  alert: 'Recharge webhooks need attention. See the details on this page.'
    end
  end

  def refresh_stats
    @payment_processor.check_api_configuration!
    @payment_processor.refresh_statistics!
    redirect_to payment_processors_path, notice: "#{@payment_processor.name} statistics refreshed."
  end

  def refresh_all
    PaymentProcessor.find_each do |processor|
      processor.check_api_configuration!
      processor.refresh_statistics!
    end
    redirect_to payment_processors_path, notice: 'All payment processor statistics refreshed.'
  end

  def seed
    PaymentProcessor.seed_defaults!
    redirect_to payment_processors_path, notice: 'Payment processors seeded.'
  end

  private

  def set_payment_processor
    @payment_processor = PaymentProcessor.find(params[:id])
  end

  def stored_webhook_health
    health = @payment_processor.webhook_health
    return if health.blank? || health['checked_at'].blank?

    health.merge('checked_at' => Time.zone.parse(health['checked_at'].to_s))
  end

  def payment_processor_params
    params.expect(payment_processor: %i[name enabled display_order payment_link webhook_url notes])
  end
end
