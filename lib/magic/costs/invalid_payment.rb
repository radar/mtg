# frozen_string_literal: true

module Magic
  module Costs
    # A cost rejected the answer it was paid with (the wrong number of cards, a creature without enough power for
    # Crew). Raised by an action applying the answer to a cost's question (`Costs::Protocol`), so `Action#answer!`
    # can report it as `Magic::InvalidAnswer` and the same question can be asked again.
    class InvalidPayment < RuntimeError; end
  end
end
