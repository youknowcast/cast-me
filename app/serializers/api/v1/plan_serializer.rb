# frozen_string_literal: true

module Api
  module V1
    class PlanSerializer
      def self.call(plan)
        participants = participants_for(plan)
                       .select { |plan_participant| plan_participant.user.family_id == plan.family_id }

        {
          id: plan.id,
          title: plan.title,
          start_time: plan.start_time&.strftime('%H:%M'),
          end_time: plan.end_time&.strftime('%H:%M'),
          participants: participants.map { |plan_participant| ParticipantSerializer.call(plan_participant) }
        }
      end

      def self.participants_for(plan)
        participants = plan.plan_participants.to_a
        return participants if participants.all? { |plan_participant| plan_participant.association(:user).loaded? }

        ActiveRecord::Associations::Preloader.new(records: participants, associations: :user).call
        participants
      end
      private_class_method :participants_for
    end
  end
end
