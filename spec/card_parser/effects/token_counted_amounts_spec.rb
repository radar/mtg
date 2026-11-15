# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "CardParser generated tokens with counted amounts and other creators" do
  include CardParserHelpers
  include_context "two player game"

  def names(player) = player.permanents.map(&:name)

  def cast_sorcery(text)
    load_card(text)
    name = text.lines.first[/\A[^{]+/].strip
    card = Card(name, owner: p1)
    p1.hand.add(card)
    p1.add_mana(black: 9)
    p1.cast(card:) { |a| a.pay_mana(black: 1) }
    game.stack.resolve!
    game.settle!
  end

  context "at sorcery speed" do
    before { go_to_main_phase! }

    it "reads \"a number of ... equal to the number of opponents you have\" as a real count (Tyranid Invasion)" do
      text = "Parsed Invasion {B}\nSorcery\nCreate a number of 3/3 green Tyranid Warrior creature tokens with trample equal to the number of opponents you have.\n"
      expect(generate(text)).to include("amount: game.opponents(controller).count")
      cast_sorcery(text)

      expect(names(p1)).to eq(["Tyranid Warrior"])
    end

    it "counts for a predefined token (\"Create a Food token for each creature you control.\")" do
      2.times { ResolvePermanent("Grizzly Bears", owner: p1) }
      ResolvePermanent("Grizzly Bears", owner: p2)
      cast_sorcery("Parsed Bywater {B}\nSorcery\nCreate a Food token for each creature you control.\n")

      expect(names(p1).count("Food")).to eq(2)
    end

    it "reads a leading \"For each opponent, you create ...\" (Endless Ranks of HYDRA)" do
      cast_sorcery("Parsed Ranks {B}\nSorcery\nFor each opponent, you create a 2/1 black Villain creature token with menace.\n")

      villains = p1.creatures.select { _1.name == "Villain" }
      expect(villains.size).to eq(1)
      expect(villains.first.has_keyword?(:menace)).to be(true)
    end

    it "counts basic land types among your lands (Spore Burst)" do
      %w[Forest Forest Island].each { ResolvePermanent(_1, owner: p1) }
      ResolvePermanent("Swamp", owner: p2)
      cast_sorcery("Parsed Burst {B}\nSorcery\nCreate a 1/1 green Saproling creature token for each basic land type among lands you control.\n")

      expect(names(p1).count("Saproling")).to eq(2)
    end

    it "counts tapped creatures you control (Crash the Party)" do
      bears = 3.times.map { ResolvePermanent("Grizzly Bears", owner: p1) }
      bears.first(2).each(&:tap!)
      cast_sorcery("Parsed Party {B}\nSorcery\nCreate a tapped 4/4 green Rhino Warrior creature token for each tapped creature you control.\n")

      rhinos = p1.creatures.select { _1.name == "Rhino Warrior" }
      expect(rhinos.size).to eq(2)
      expect(rhinos).to all(be_tapped)
    end

    it "counts an artifact subtype you control (\"for each Food you control\")" do
      cast_sorcery("Parsed Feast {B}\nSorcery\nCreate two Food tokens.\n")
      cast_sorcery("Parsed Cookout {B}\nSorcery\nCreate a 1/1 colorless Human creature token for each Food you control.\n")

      expect(names(p1).count("Human")).to eq(2)
    end

    it "counts cards with its own name in your graveyard (Undead Servant)" do
      text = "Parsed Servant {B}\nSorcery\nCreate a 2/2 black Zombie creature token for each card named ~ in your graveyard.\n"
      load_card(text)
      2.times { p1.graveyard.add(Card("Parsed Servant", owner: p1)) }
      p2.graveyard.add(Card("Parsed Servant", owner: p2))
      cast_sorcery(text)

      # The spell itself goes to the graveyard after it resolves, so two.
      expect(names(p1).count("Zombie")).to eq(2)
    end

    it "gives the destroyed permanent's controller the tokens (\"Its controller creates two Map tokens.\")" do
      bear = ResolvePermanent("Grizzly Bears", owner: p2)
      load_card("Parsed Lost {B}\nSorcery\nDestroy target creature. Its controller creates two Map tokens.\n")
      card = Card("Parsed Lost", owner: p1)
      p1.hand.add(card)
      p1.add_mana(black: 1)
      p1.cast(card:) { |a| a.pay_mana(black: 1).targeting(bear) }
      game.stack.resolve!
      game.settle!

      expect(p2.graveyard.cards.map(&:name)).to eq(["Grizzly Bears"])
      expect(names(p2)).to eq(%w[Map Map])
      expect(names(p1)).not_to include("Map")
    end

    it "gives the exiled card's owner the token (\"Its owner creates ...\", Funeral Pyre)" do
      bear = Card("Grizzly Bears", owner: p2)
      p2.graveyard.add(bear)
      load_card("Parsed Pyre {B}\nInstant\nExile target card from a graveyard. Its owner creates a 1/1 white Spirit creature token with flying.\n")
      card = Card("Parsed Pyre", owner: p1)
      p1.hand.add(card)
      p1.add_mana(black: 1)
      p1.cast(card:) { |a| a.pay_mana(black: 1).targeting(bear) }
      game.stack.resolve!
      game.settle!

      expect(game.exile.cards).to include(bear)
      expect(names(p2)).to eq(["Spirit"])
      expect(names(p1)).not_to include("Spirit")
    end

    it "has each player create the tokens (\"Each player creates a Treasure token.\")" do
      cast_sorcery("Parsed Rankle {B}\nSorcery\nEach player creates a Treasure token.\n")

      expect(names(p1)).to eq(["Treasure"])
      expect(names(p2)).to eq(["Treasure"])
    end

    it "has only the opponents create the tokens (Captive Audience's mode)" do
      cast_sorcery("Parsed Audience {B}\nSorcery\nEach opponent creates five 2/2 black Zombie creature tokens.\n")

      expect(names(p2)).to eq(["Zombie"] * 5)
      expect(names(p1)).to be_empty
    end
  end

  it "counts your devotion (Evangel of Heliod)" do
    go_to_main_phase!
    ResolvePermanent("Serra Angel", owner: p1)
    load_card("Parsed Evangel {4}{W}{W}\nCreature — Human Cleric\nWhen ~ enters, create a number of 1/1 white Soldier creature tokens equal to your devotion to white.\n1/2\n")
    ResolvePermanent("Parsed Evangel", owner: p1)

    # Serra Angel {3}{W}{W} and the Evangel {4}{W}{W}.
    expect(names(p1).count("Soldier")).to eq(4)
  end

  it "counts nontoken creatures that died this turn (Gadrak's trigger)" do
    load_card("Parsed Gadrak {2}{R}\nCreature — Dragon\nAt the beginning of your end step, create a Treasure token for each nontoken creature that died this turn.\n5/4\n")
    ResolvePermanent("Parsed Gadrak", owner: p1)
    ResolvePermanent("Grizzly Bears", owner: p2).destroy!
    game.settle!
    p1.add_mana(white: 1)
    load_card("Parsed Bird {W}\nInstant\nCreate a 1/1 white Bird creature token.\n")
    bird_card = Card("Parsed Bird", owner: p1)
    p1.hand.add(bird_card)
    p1.cast(card: bird_card) { |a| a.pay_mana(white: 1) }
    game.stack.resolve!
    game.settle!
    p1.creatures.find { _1.name == "Bird" }.destroy!
    game.settle!

    current_turn.end!
    game.settle!

    expect(names(p1).count("Treasure")).to eq(1)
  end

  it "reads \"that many\" as the number of attackers (\"Whenever you attack with one or more creatures\")" do
    load_card("Parsed Rousing {G}{W}\nEnchantment\nWhenever you attack with one or more creatures, create that many 1/1 green and white Citizen creature tokens.\n")
    ResolvePermanent("Parsed Rousing", owner: p1)
    bears = 2.times.map { ResolvePermanent("Grizzly Bears", owner: p1) }
    skip_to_combat!
    current_turn.declare_attackers!
    bears.each { p1.declare_attacker(attacker: _1, target: p2) }
    current_turn.attackers_declared!
    game.settle!

    expect(names(p1).count("Citizen")).to eq(2)
  end
end
