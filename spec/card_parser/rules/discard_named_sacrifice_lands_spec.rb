# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"Discard another card named ~, Sacrifice two Mountains: ...\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Embermage {R}\nCreature — Goblin Wizard\n" \
      "Discard another card named Parsed Embermage, Sacrifice two Mountains: Parsed Embermage deals 4 damage to any target.\n1/1\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedEmbermage)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:mage) { ResolvePermanent("Parsed Embermage", owner: p1) }
  let!(:other) { Card("Parsed Embermage", owner: p1).tap { p1.hand.add(_1) } }
  let!(:mountains) { 2.times.map { ResolvePermanent("Mountain", owner: p1) } }
  let(:ability) { mage.activated_abilities.first }

  def activate(discard: other, sacrifice: mountains, target: p2)
    p1.activate_ability(ability: ability) do |action|
      action.targeting(target)
      action.pay_discard(discard)
      sacrifice.each { action.pay_sacrifice(_1) }
    end
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "discards a same-named card and sacrifices two Mountains to deal 4 damage" do
    activate
    game.stack.resolve!
    game.settle!

    expect(p2.life).to eq(16)
    expect(p1.graveyard.cards).to include(other)
    expect(p1.lands).to be_empty
  end

  it "can't discard a card with another name" do
    bears = Card("Grizzly Bears", owner: p1).tap { p1.hand.add(_1) }

    expect { activate(discard: bears) }.to raise_error(RuntimeError, /Invalid target chosen for discard/)
  end

  it "needs two Mountains to be able to pay" do
    mountains.last.sacrifice!
    game.settle!

    expect(ability.costs.grep(Magic::Costs::Sacrifice).map(&:choices).map(&:size)).to eq([1, 1])
  end
end
