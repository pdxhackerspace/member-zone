# "Public view" for the training catalog: lets an admin, steward, or trainer see the catalog
# and topic pages as a member who is none of those would.
#
# The setting lives in the session until it is switched off again (or the session ends). It
# only changes what the catalog renders: the pages ask `catalog_viewer`, `catalog_admin?`,
# and `catalog_can?` instead of the real account, and in public view those answer for an
# unsaved stand-in member who holds no trainings, trainer appointments, or privileges.
# Actions that act for the real account (sending a message) never use the stand-in.
module TrainingCatalogPublicView
  extend ActiveSupport::Concern

  SESSION_KEY = :training_catalog_public_view

  included do
    helper_method :catalog_viewer, :catalog_admin?, :catalog_can?, :catalog_actor,
                  :public_view?, :public_view_available?
  end

  def toggle_public_view
    if public_view_available?
      session[SESSION_KEY] = !session[SESSION_KEY]
    else
      session.delete(SESSION_KEY)
    end
    redirect_back_or_to training_catalog_path
  end

  private

  # Admins, trainers, and stewards (members trained in a topic that has subtopics) see more
  # of the catalog than everyone else, so only they get the switch.
  def public_view_available?
    return @public_view_available if defined?(@public_view_available)

    @public_view_available = current_user_admin? ||
                             current_user.trainer_capabilities.exists? ||
                             steward?(current_user)
  end

  # Only the pages read it; contact always acts as the real account.
  def public_view?
    action_name.in?(%w[index show]) && session[SESSION_KEY].present? && public_view_available?
  end

  # Who the catalog renders for: the signed-in member, or in public view a stand-in member
  # with nothing conferred.
  def catalog_viewer
    @catalog_viewer ||= public_view? ? User.new(is_admin: false) : current_user
  end

  def catalog_admin?
    catalog_viewer.is_admin? || false
  end

  def catalog_can?(privilege, topic: nil)
    return can?(privilege, topic: topic) unless public_view?

    catalog_viewer.can?(privilege, topic: topic)
  end

  # The account that acts on the page (pausing training): the real one, unless public view
  # is showing the page as the stand-in.
  def catalog_actor
    public_view? ? catalog_viewer : true_user
  end

  def steward?(user)
    Training.active
            .where(trainee: user)
            .exists?(training_topic_id: TrainingTopic.where.not(parent_id: nil).select(:parent_id))
  end
end
