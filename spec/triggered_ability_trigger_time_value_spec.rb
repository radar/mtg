# frozen_string_literal: true

require "spec_helper"

RSpec.describe "TriggeredAbility.trigger_time_value" do
  include_context "two player game"

  let(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let(:event) { Magic::Events::AttackersDeclared.new(active_player: p1, turn: current_turn, attacks: []) }

  let(:ability_class) do
    creature = bears
    Class.new(Magic::TriggeredAbility) do
      trigger_time_value(:power_then) { creature.power }

      define_method(:call) { power_then }
    end
  end

  it "keeps the value read when the ability triggers" do
    ability = ability_class.new(event:, actor: bears)
    expect(ability.trigger!).to be(true)
    bears.modify_power(3)
    game.tick!

    expect(bears.power).to eq(5)
    expect(ability.call).to eq(2)
  end

  it "captures the value when a subclass overrides trigger!" do
    subclass = Class.new(ability_class) do
      def trigger! = should_perform?
    end
    ability = subclass.new(event:, actor: bears)
    ability.trigger!
    bears.modify_power(3)
    game.tick!

    expect(ability.call).to eq(2)
  end

  it "does not capture when the ability does not trigger" do
    subclass = Class.new(ability_class) do
      def should_perform? = false
    end
    ability = subclass.new(event:, actor: bears)
    expect(ability.trigger!).to be(false)
    bears.modify_power(3)
    game.tick!

    expect(ability.call).to eq(5)
  end

  it "gives a copy the original's trigger-time values" do
    ability = ability_class.new(event:, actor: bears)
    ability.trigger!
    bears.modify_power(3)
    game.tick!

    expect(ability.copy_and_call!).to eq(2)
  end
end
