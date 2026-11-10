# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"Activate only if you've paid or lost four or more {E} this turn.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Spender {1}{U}\nArtifact\n{T}: Draw a card. Activate only if you've paid or lost four or more {E} this turn.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedSpender)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  def give_energy(source, amount)
    game.add_effect(Magic::Effects::AddCounterToPlayer.new(source: source, player: p1, counter_type: "energy", amount: amount, target: p1))
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "reads the condition into requirements_met?" do
    rule = Magic::CardParser::Rules::ActivatedAbility.parse(text.lines[2].chomp)
    expect(rule.only_if).to eq("game.current_turn.energy_paid_by_player(controller) >= 4")
  end

  it "can't be activated before four energy are paid" do
    permanent = ResolvePermanent("Parsed Spender", owner: p1)
    give_energy(permanent, 6)
    p1.pay_energy!(3)

    expect(permanent.activated_abilities.first.requirements_met?).to be(false)
  end

  it "can be activated once four energy are paid" do
    permanent = ResolvePermanent("Parsed Spender", owner: p1)
    give_energy(permanent, 6)
    p1.pay_energy!(4)

    expect(permanent.activated_abilities.first.requirements_met?).to be(true)
  end
end
