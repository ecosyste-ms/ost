class ContributorsController < ApplicationController
  def index
    scope = Contributor.display.order('reviewed_projects_count DESC')
    @pagy, @contributors = pagy(scope)
  end

  def show
    @contributor = Contributor.visible.find(params[:id])
  end
end