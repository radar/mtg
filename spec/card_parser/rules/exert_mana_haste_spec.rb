# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Rules::ExertManaHaste do
  include_context "two player game"

  let(:text) do
    "Parsed Exert Arena\nLand\n{T}: Add {R}.\n" \
      "{R}, {T}, Exert ~: Add {R}{R}. If that mana is spent on a creature spell, it gains haste until end of turn.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedExertArena)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:arena) { ResolvePermanent("Parsed Exert Arena", owner: p1) }

  def exert!
    p1.add_mana(red: 1)
    p1.activate_ability(ability: arena.activated_abilities.last) { |a| a.pay_mana(red: 1) }
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "exerts to add {R}{R}" do
    exert!

    expect(p1.restricted_mana.map(&:color)).to eq(%i[red red])
    expect(arena).to be_tapped
  end

  it "does not untap during your next untap step after exerting" do
    exert!
    game.next_turn
    game.next_turn
    go_to_main_phase!

    expect(arena).to be_tapped
  end

  it "gives a creature spell cast with that mana haste" do
    exert!
    p1.add_mana(green: 1)
    bears = Card("Grizzly Bears", owner: p1)
    p1.hand.add(bears)

    p1.cast(card: bears) { |a| a.pay_mana(generic: { red: 1 }, green: 1) }
    game.stack.resolve!
    game.tick!

    expect(p1.creatures.find { _1.name == "Grizzly Bears" }).not_to be_summoning_sick
  end

  it "gives no haste to a creature spell paid for with other mana" do
    exert!
    p1.add_mana(green: 2)
    bears = Card("Grizzly Bears", owner: p1)
    p1.hand.add(bears)

    p1.cast(card: bears) { |a| a.pay_mana(generic: { green: 1 }, green: 1) }
    game.stack.resolve!
    game.tick!

    expect(p1.creatures.find { _1.name == "Grizzly Bears" }).to be_summoning_sick
  end
end
