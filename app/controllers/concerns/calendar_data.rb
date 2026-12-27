module CalendarData
  extend ActiveSupport::Concern

  private

  def set_calendar_data(date)
    @date = date
    @holidays = HolidayService.holidays
    if my_scope?
      set_my_calendar_data(date)
    else
      set_family_calendar_data(date)
    end
  end

  def set_my_calendar_data(date)
    @date = date
    @target_users = [current_user]
    @health_episodes_by_user = health_episodes_index(date)
    @family_plans = current_user.family.plans.for_date(date)
                                .left_joins(:plan_participants)
                                .where(plan_participants: { user_id: current_user.id, status: %i[joined pending] })
                                .includes(:participants, :plan_participants, :last_edited_by)
                                .distinct
                                .ordered_by_time
    @family_tasks = current_user.tasks.for_date(date).ordered_by_priority
    @family_meals = current_user.family.meals.for_date(date)
                                .visible_to_user(current_user.id)
                                .includes(:user, :foods)
                                .ordered_by_meal_type
  end

  def set_family_calendar_data(date)
    @date = date
    set_target_users
    @health_episodes_by_user = health_episodes_index(date)
    @family_plans = current_user.family.plans.for_date(date)
                                .includes(:participants, :plan_participants, :last_edited_by)
                                .ordered_by_time
    @family_tasks = current_user.family.tasks.for_date(date).includes(:user).ordered_by_priority
    @family_meals = current_user.family.meals.for_date(date)
                                .includes(:user, :foods)
                                .ordered_by_meal_type
  end

  def set_target_users
    @target_users = if params[:filter_user_id].present? && params[:filter_user_id] != 'all'
                      [User.find(params.expect(:filter_user_id))]
                    else
                      current_user.family.users
                    end
  end

  def health_episodes_index(date)
    current_user.family.health_episodes
                .overlapping(date, date)
                .includes(:user)
                .ordered_by_started_on
                .group_by(&:user_id)
  end

  def calendar_update_streams(plan)
    set_calendar_data(plan.date)
    [
      turbo_stream.update('daily_details', partial: 'calendar/daily_view', locals: { date: @date }),
      turbo_stream.replace("calendar-cell-#{plan.date}",
                           partial: 'calendar/calendar_grid_cell',
                           locals: { day: plan.date, date: @date, plans: @family_plans, tasks: @family_tasks,
                                     scope: current_scope, holidays: @holidays }),
      turbo_stream.append('side-panel', "<div data-controller='side-panel-closer'></div>".html_safe)
    ]
  end
end
