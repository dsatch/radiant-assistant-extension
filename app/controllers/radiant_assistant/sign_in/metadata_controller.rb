module RadiantAssistant
  module SignIn
    # Tells an app how to sign in here. It holds only addresses.
    class MetadataController < Doorkeeper::MetadataController
      include ThisSite
    end
  end
end
