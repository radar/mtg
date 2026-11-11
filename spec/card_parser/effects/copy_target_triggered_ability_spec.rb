# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Copy target triggered ability you control. You may choose new targets for the copy." do
  include_context "two player game"

  let(:text) do
    "Parsed Kirol Twin {1}{R/W}{R/W}\nLegendary Creature — Vampire Cleric\n" \
      "Tap two untapped creatures you control: Copy target triggered ability you control. You may choose new targets for the copy. Activate only once each turn.\n3/3\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedKirolTwin)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  before { go_to_main_phase! }

  let!(:kirol) { ResolvePermanent("Parsed Kirol Twin", owner: p1) }
  let!(:helper) { ResolvePermanent("Grizzly Bears", owner: p1) }

  def stack_upkeep_trigger
    ResolvePermanent("Bitterbloom Bearer", owner: p1)
    game.notify!(Magic::Events::BeginningOfUpkeep.new(player: p1))
    game.check_state_based_actions!
    game.stack.abilities.find { _1.is_a?(Magic::Cards::BitterbloomBearer::UpkeepTrigger) }
  end

  def copy(trigger)
    p1.activate_ability(ability: kirol.activated_abilities.first) { _1.pay_multi_tap([kirol, helper]).targeting(trigger) }
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "copies a triggered ability you control, so its effect happens twice" do
    trigger = stack_upkeep_trigger
    life = p1.life
    copy(trigger)
    game.stack.resolve!
    game.settle!

    expect(p1.life).to eq(life - 2)
    expect(p1.creatures.count { _1.name == "Faerie" }).to eq(2)
  end

  it "can only be activated once each turn" do
    trigger = stack_upkeep_trigger
    copy(trigger)
    kirol.untap!
    helper.untap!

    expect { copy(trigger) }.to raise_error(Magic::IllegalAction)
  end

  it "only targets triggered abilities you control" do
    stack_upkeep_trigger

    choices = kirol.activated_abilities.first.target_choices
    expect(choices).to all(be_a(Magic::TriggeredAbility))
    expect(choices.map(&:controller)).to all(eq(p1))
  end
end
