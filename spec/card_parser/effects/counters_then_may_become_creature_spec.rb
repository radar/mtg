# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"{4}: Put two +1/+1 counters on ~. Then you may have it become a 0/0 Elemental creature until end of turn. It's still a land.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Barrens\nLand\n{T}: Add {C}.\n{4}: Put two +1/+1 counters on this land. Then you may have it become a 0/0 Elemental creature until end of turn. It's still a land.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedBarrens)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  let!(:land) { ResolvePermanent("Parsed Barrens", owner: p1) }

  def activate
    p1.add_mana(red: 4)
    p1.activate_ability(ability: land.activated_abilities.last) { _1.pay_mana(generic: { red: 4 }) }
    game.stack.resolve!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "puts two +1/+1 counters on it and, if chosen, makes it a 2/2 Elemental land creature until end of turn" do
    activate
    game.resolve_choice!

    expect(land.counters.of_type(Magic::Counters::Plus1Plus1).count).to eq(2)
    expect(land).to be_creature
    expect(land).to be_land
    expect(land.type?("Elemental")).to eq(true)
    expect([land.power, land.toughness]).to eq([2, 2])

    current_turn.end!
    current_turn.cleanup!
    expect(land).not_to be_creature
  end

  it "only adds counters when declined" do
    activate
    game.skip_choice!

    expect(land.counters.of_type(Magic::Counters::Plus1Plus1).count).to eq(2)
    expect(land).not_to be_creature
  end

  it "keeps the counters for a later activation" do
    activate
    game.skip_choice!
    activate
    game.resolve_choice!

    expect([land.power, land.toughness]).to eq([4, 4])
  end
end
