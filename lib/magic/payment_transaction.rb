module Magic
  # 733.1. Costs can change zones, create triggers and change other costs
  # before the action is submitted. Restore existing objects in place so
  # references held by callers, choices and event listeners stay valid.
  class PaymentTransaction
    module Actions
      %i[cast_as play_land activate_ability activate_loyalty_ability cycle ninjutsu suspend
         unlock_door turn_face_up].each do |name|
        define_method(name) do |*args, **options, &block|
          PaymentTransaction.run(game, options) { super(*args, **options, &block) }
        end
      end
    end

    def self.run(game, options)
      return yield unless game

      transaction = new(game, options)
      previous = game.payment_transaction
      turn = game.current_turn
      mana = options.is_a?(Magic::Actions::ActivateManaAbility) ||
        (options.is_a?(Hash) && options[:ability].is_a?(ManaAbility))
      if mana && turn&.attack_payment_pending?
        turn.lock_attack_cost!
        transaction.attach_attack_payment(turn.attack_payment)
      end
      game.payment_transaction = transaction
      begin
        yield
      rescue StandardError
        transaction.restore!
        raise
      ensure
        game.payment_transaction = previous
      end
    end

    def initialize(game, options)
      @parent = game.payment_transaction
      @objects = {}.compare_by_identity
      @structs = {}.compare_by_identity
      @containers = {}.compare_by_identity
      @seen = {}.compare_by_identity
      capture(game)
      capture(options)
    end

    def attach_attack_payment(payment)
      @parent ||= payment
    end

    def complete!
      @complete = true
    end

    # An irreversible library action also prevents reversing a containing
    # action, e.g. a mana ability activated during payment.
    def irreversible!
      complete!
      @parent&.irreversible!
    end

    def restore!
      return if @complete

      @objects.each do |object, state|
        (object.instance_variables - state.keys).each { object.remove_instance_variable(_1) }
        state.each { |key, value| object.instance_variable_set(key, value) }
      end
      @structs.each { |object, fields| fields.each { |key, value| object[key] = value } }
      @containers.each { |collection, contents| collection.replace(contents) }
    end

    private

    def capture(object)
      return if @seen.key?(object)
      @seen[object] = true
      case object
      when Array, Hash
        @containers[object] = object.dup unless object.frozen?
        if object.is_a?(Hash)
          object.each { |key, value| capture(key); capture(value) }
        else
          object.each { capture(_1) }
        end
      when Struct
        @structs[object] = object.to_h unless object.frozen?
        object.each { capture(_1) }
      when Data
        object.to_h.each_value { capture(_1) }
      when PaymentTransaction, Agent, Module
        return
      else
        return unless object.class.name&.start_with?("Magic::") || object.is_a?(Card) || object.is_a?(Ability)
        state = object.instance_variables.to_h { |key| [key, object.instance_variable_get(key)] }
        @objects[object] = state unless object.frozen?
        state.each { |key, value| capture(value) unless %i[@logger @agent @observer @payment_transaction].include?(key) }
      end
    end
  end
end
