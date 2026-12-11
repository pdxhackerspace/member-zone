# Vocabulary for retrieval-augmented lookups. Both lists are narrowed deliberately:
#
#   - Interests are member-submitted free text. Unmoderated suggestions are not vocabulary
#     yet and must not leave the application.
#   - Training topics are the vehicle privileges are conferred through, so the full list is
#     a partial map of who can do what. Only the topics already offered to members go out.
#
# Signed-in members may read it. A machine client may instead present RAG_TOKEN, as
# ?token= or Authorization: Bearer. That secret is checked only here: it does not create
# a session, and no other endpoint reads it. See docs/rag.md.
class RagController < AuthenticatedController
  RATE_LIMIT = 60

  # Both callbacks are prepended, and the later declaration runs first, so a guess is
  # counted before it is checked. The session requirement stays in place and is skipped
  # only when this request's secret matches.
  prepend_before_action :refuse_wrong_rag_token
  rate_limit to: RATE_LIMIT, within: 1.minute, store: RateLimiting.store,
             by: -> { request.remote_ip }, with: -> { head :too_many_requests },
             prepend: true
  skip_before_action :require_authenticated_user!, if: :rag_token_accepted?

  def index
    response.headers['Cache-Control'] = 'no-store'
    render json: {
      interests: Interest.approved.alphabetical.pluck(:name),
      training_topics: TrainingTopic.offered_for_members.order(:name).pluck(:name)
    }
  end

  private

  # A presented token that does not match is a refusal, not an invitation to sign in.
  # No token at all keeps the browser redirect from require_authenticated_user!.
  def refuse_wrong_rag_token
    return unless rag_token_rejected?

    Rails.logger.info("[Rag] refused token from #{request.remote_ip}")
    response.headers['WWW-Authenticate'] = RagAccess::REALM
    head :unauthorized
  end

  def rag_token_accepted?
    RagAccess.accepted?(authorization: request.authorization, query_token: params[:token])
  end

  def rag_token_rejected?
    RagAccess.rejected?(authorization: request.authorization, query_token: params[:token])
  end
end
