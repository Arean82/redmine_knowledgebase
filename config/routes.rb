RedmineApp::Application.routes.draw do
	get 'knowledgebase', to: 'knowledgebase_overview#index', as: 'knowledgebase_overview'

	scope "/projects/:project_id/knowledgebase" do
		resources :categories
		get 'articles/:id/diff/:version/vs/:version_from', :controller => 'articles', :action => 'diff'
		get 'articles/:id/diff/:version', :controller => 'articles', :action => 'diff'
		resources :articles do
			collection do
				get "tagged"
				get "authored"
				post "preview"
			end

			get "comment"

			member do
				patch "preview"
				post "add_comment"
				post "destroy_comment"
				post "rate"
				get  "diff"
				get  "version"
				match "revert", :via => [:get, :post]
				get    "comments",             :action => 'comments'
				post   "comments",             :action => 'add_comment'
				delete "comments/:comment_id", :action => 'destroy_comment'
			end
		end
	end
end
