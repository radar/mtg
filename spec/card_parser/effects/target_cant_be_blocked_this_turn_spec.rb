# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"{T}: Another target creature with power 2 or less can't be blocked this turn.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Smuggler {2}{R}\nCreature — Goblin Rogue\nHaste\n{T}: Another target creature with power 2 or less can't be blocked this turn.\n2/2\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedSmuggler)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  let!(:smuggler) { ResolvePermanent("Parsed Smuggler", owner: p1) }
  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let!(:dreadmaw) { ResolvePermanent("Colossal Dreadmaw", owner: p1) }
  let!(:blocker) { ResolvePermanent("Grizzly Bears", owner: p2) }
  let(:ability) { smuggler.activated_abilities.first }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "targets only other creatures with power 2 or less" do
    expect(ability.valid_targets?(bears)).to eq(true)
    expect(ability.valid_targets?(smuggler)).to eq(false)
    expect(ability.valid_targets?(dreadmaw)).to eq(false)
  end

  it "taps itself and makes the target unblockable this turn only" do
    p1.activate_ability(ability:) { _1.targeting(bears) }
    game.stack.resolve!

    expect(smuggler).to be_tapped
    expect(bears.can_be_blocked?(blocker)).to eq(false)
    expect(smuggler.can_be_blocked?(blocker)).to eq(true)

    game.next_turn
    expect(bears.can_be_blocked?(blocker)).to eq(true)
  end
end
