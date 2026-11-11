# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

# StaticBuff subjects built from parts: attacking / colour / creature type / "of the chosen type|color" /
# "with flying" / "with +1/+1 counters on them", "each creature you control with a +1/+1 counter on it",
# two subjects joined by "and", and a leading "During your turn,".
RSpec.describe "StaticBuff built-up subjects" do
  include CardParserHelpers
  include_context "two player game"

  def card(text)
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
  end

  before { go_to_main_phase! }

  context "Attacking creatures you control get +1/+0. (Goblin Oriflamme)" do
    before { card("Parsed Oriflamme {1}{R}\nEnchantment\nAttacking creatures you control get +1/+0.\n") }

    it "pumps only attacking creatures you control" do
      ResolvePermanent("Parsed Oriflamme", owner: p1)
      attacker = ResolvePermanent("Grizzly Bears", owner: p1)
      bystander = ResolvePermanent("Grizzly Bears", owner: p1)
      game.tick!
      expect(attacker.power).to eq(2)

      skip_to_combat!
      current_turn.declare_attackers!
      p1.declare_attacker(attacker: attacker, target: p2)
      current_turn.attackers_declared!
      game.tick!

      expect(attacker.power).to eq(3)
      expect(attacker.toughness).to eq(2)
      expect(bystander.power).to eq(2)
    end
  end

  context "Creatures you control of the chosen color get +1/+0. (Heraldic Banner)" do
    before do
      card("Parsed Banner {3}\nArtifact\nAs ~ enters, choose a color.\nCreatures you control of the chosen color get +1/+0.\n")
    end

    it "pumps your creatures of the chosen color only" do
      ResolvePermanent("Parsed Banner", owner: p1)
      game.resolve_choice!(color: :green)
      bears = ResolvePermanent("Grizzly Bears", owner: p1)
      goblin = ResolvePermanent("Raging Goblin", owner: p1)
      theirs = ResolvePermanent("Grizzly Bears", owner: p2)
      game.tick!

      expect(bears.power).to eq(3)
      expect(goblin.power).to eq(1)
      expect(theirs.power).to eq(2)
    end
  end

  context "During your turn, creatures you control with +1/+1 counters on them have first strike. (Inspiring Paladin)" do
    before do
      card("Parsed Paladin {2}{W}\nCreature — Human Knight\nDuring your turn, creatures you control with +1/+1 counters on them have first strike.\n3/3\n")
    end

    let!(:paladin) { ResolvePermanent("Parsed Paladin", owner: p1) }
    let!(:countered) { ResolvePermanent("Grizzly Bears", owner: p1) }
    let!(:plain) { ResolvePermanent("Grizzly Bears", owner: p1) }

    before do
      countered.add_counter(Magic::Counters::Plus1Plus1)
      game.tick!
    end

    it "gives first strike to creatures with a +1/+1 counter during your turn" do
      expect(countered).to have_keyword(Magic::Keywords::FIRST_STRIKE)
      expect(plain).not_to have_keyword(Magic::Keywords::FIRST_STRIKE)
    end

    it "does nothing during an opponent's turn" do
      game.next_turn
      game.tick!
      expect(countered).not_to have_keyword(Magic::Keywords::FIRST_STRIKE)
    end
  end

  context "During your turn, equipped creature gets +2/+0 and has first strike. (Quick-Draw Katana)" do
    before do
      card("Parsed Katana {2}\nArtifact — Equipment\nDuring your turn, equipped creature gets +2/+0 and has first strike.\nEquip {2}\n")
    end

    it "buffs the equipped creature only during your turn" do
      katana = ResolvePermanent("Parsed Katana", owner: p1)
      bears = ResolvePermanent("Grizzly Bears", owner: p1)
      katana.attach_to!(bears)
      game.tick!

      expect(bears.power).to eq(4)
      expect(bears).to have_keyword(Magic::Keywords::FIRST_STRIKE)

      game.next_turn
      game.tick!
      expect(bears.power).to eq(2)
      expect(bears).not_to have_keyword(Magic::Keywords::FIRST_STRIKE)
    end
  end

  context "Each creature you control with a +1/+1 counter on it has trample. (Gnarlid Colony)" do
    before { card("Parsed Colony {1}{G}\nCreature — Beast\nEach creature you control with a +1/+1 counter on it has trample.\n2/2\n") }

    it "gives trample to your creatures with a +1/+1 counter" do
      ResolvePermanent("Parsed Colony", owner: p1)
      countered = ResolvePermanent("Grizzly Bears", owner: p1)
      plain = ResolvePermanent("Grizzly Bears", owner: p1)
      theirs = ResolvePermanent("Grizzly Bears", owner: p2)
      [countered, theirs].each { _1.add_counter(Magic::Counters::Plus1Plus1) }
      game.tick!

      expect(countered).to have_keyword(Magic::Keywords::TRAMPLE)
      expect(plain).not_to have_keyword(Magic::Keywords::TRAMPLE)
      expect(theirs).not_to have_keyword(Magic::Keywords::TRAMPLE)
    end
  end

  context "Other Angels you control get +1/+1 and have lifelink. (Lyra Dawnbringer)" do
    before { card("Parsed Lyra {3}{W}{W}\nLegendary Creature — Angel\nOther Angels you control get +1/+1 and have lifelink.\n5/5\n") }

    it "buffs other Angels, not itself or non-Angels" do
      lyra = ResolvePermanent("Parsed Lyra", owner: p1)
      angel = ResolvePermanent("Serra Angel", owner: p1)
      bears = ResolvePermanent("Grizzly Bears", owner: p1)
      game.tick!

      expect([angel.power, angel.toughness]).to eq([5, 5])
      expect(angel).to have_keyword(Magic::Keywords::LIFELINK)
      expect(lyra.power).to eq(5)
      expect(lyra).not_to have_keyword(Magic::Keywords::LIFELINK)
      expect(bears.power).to eq(2)
    end
  end

  context "Other Elf creatures you control get +1/+1. (Dwynen)" do
    before { card("Parsed Dwynen {2}{G}{G}\nCreature — Elf Warrior\nOther Elf creatures you control get +1/+1.\n3/4\n") }

    it "buffs other Elves only" do
      dwynen = ResolvePermanent("Parsed Dwynen", owner: p1)
      elf = ResolvePermanent("Llanowar Elves", owner: p1)
      bears = ResolvePermanent("Grizzly Bears", owner: p1)
      game.tick!

      expect(elf.power).to eq(2)
      expect(bears.power).to eq(2)
      expect(dwynen.power).to eq(3)
    end
  end

  context "Other creatures you control of the chosen type get +1/+1. (Adaptive Automaton)" do
    before do
      card("Parsed Automaton {3}\nArtifact Creature — Construct\nAs ~ enters, choose a creature type.\nOther creatures you control of the chosen type get +1/+1.\n2/2\n")
    end

    it "buffs other creatures of the chosen type" do
      ResolvePermanent("Parsed Automaton", owner: p1)
      game.resolve_choice!(creature_type: "Elf")
      elf = ResolvePermanent("Llanowar Elves", owner: p1)
      bears = ResolvePermanent("Grizzly Bears", owner: p1)
      game.tick!

      expect(elf.power).to eq(2)
      expect(bears.power).to eq(2)
    end
  end

  context "Other creatures you control with flying get +1/+1. (Empyrean Eagle)" do
    before { card("Parsed Eagle {1}{W}{U}\nCreature — Bird Spirit\nFlying\nOther creatures you control with flying get +1/+1.\n2/3\n") }

    it "buffs your other flyers" do
      eagle = ResolvePermanent("Parsed Eagle", owner: p1)
      angel = ResolvePermanent("Serra Angel", owner: p1)
      bears = ResolvePermanent("Grizzly Bears", owner: p1)
      game.tick!

      expect(angel.power).to eq(5)
      expect(bears.power).to eq(2)
      expect(eagle.power).to eq(2)
    end
  end

  context "Other green creatures you control get +1/+1. / Other white ... (Wilt-Leaf Liege)" do
    before do
      card("Parsed Liege {1}{G}{W}\nCreature — Elf Knight\nOther green creatures you control get +1/+1.\nOther white creatures you control get +1/+1.\n4/4\n")
    end

    it "buffs green and white creatures, a green-white one twice" do
      liege = ResolvePermanent("Parsed Liege", owner: p1)
      bears = ResolvePermanent("Grizzly Bears", owner: p1)
      lions = ResolvePermanent("Savannah Lions", owner: p1)
      goblin = ResolvePermanent("Raging Goblin", owner: p1)
      game.tick!

      expect(bears.power).to eq(3)
      expect(lions.power).to eq(3)
      expect(goblin.power).to eq(1)
      expect(liege.power).to eq(4)
    end
  end

  context "Skeletons you control and other Zombies you control get +1/+1 and have deathtouch. (Death Baron)" do
    before do
      card("Parsed Bones {B}\nCreature — Skeleton\n1/1\n")
      card("Parsed Baron {1}{B}{B}\nCreature — Zombie Wizard\nSkeletons you control and other Zombies you control get +1/+1 and have deathtouch.\n2/2\n")
    end

    it "buffs Skeletons and other Zombies" do
      baron = ResolvePermanent("Parsed Baron", owner: p1)
      bones = ResolvePermanent("Parsed Bones", owner: p1)
      corpse = ResolvePermanent("Walking Corpse", owner: p1)
      bears = ResolvePermanent("Grizzly Bears", owner: p1)
      game.tick!

      expect(bones.power).to eq(2)
      expect(bones).to have_keyword(Magic::Keywords::DEATHTOUCH)
      expect(corpse.power).to eq(3)
      expect(corpse).to have_keyword(Magic::Keywords::DEATHTOUCH)
      expect(baron.power).to eq(2)
      expect(baron).not_to have_keyword(Magic::Keywords::DEATHTOUCH)
      expect(bears.power).to eq(2)
    end
  end
end
